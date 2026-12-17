require "net/http"
require "json"
require "uri"

# Action Mailer delivery method for transactional HTTPS APIs.
# Registered as :http_email. Provider selected via settings[:provider].
class HttpEmailDeliveryMethod
  OPEN_TIMEOUT = 10
  READ_TIMEOUT = 20

  PROVIDERS = %w[resend brevo sendgrid mailgun].freeze

  Payload = Struct.new(
    :from_email, :from_name, :to, :subject, :html, :text, :reply_to,
    keyword_init: true
  )

  # Optional callable for tests: ->(request_spec) { Net::HTTPResponse }
  cattr_accessor :request_handler

  attr_accessor :settings

  def initialize(values)
    self.settings = values || {}
  end

  def deliver!(mail)
    api_key = settings[:api_key].to_s
    raise ArgumentError, "Email API key is missing" if api_key.blank?

    provider_key = settings[:provider].to_s
    provider = provider_for(provider_key)
    payload = build_payload(mail)
    spec = provider.build(api_key: api_key, payload: payload, settings: settings)
    response = self.class.perform(spec)
    code = response.code.to_i
    return self if code.between?(200, 299)

    body = response.body.to_s.truncate(300)
    raise "#{provider_key} API HTTP #{code}: #{body.presence || 'empty body'}"
  end

  def self.perform(spec)
    return request_handler.call(spec) if request_handler

    uri = spec.fetch(:uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = READ_TIMEOUT

    request = Net::HTTP::Post.new(uri)
    spec.fetch(:headers).each { |key, value| request[key] = value }
    if (basic = spec[:basic_auth])
      request.basic_auth(basic.fetch(:user), basic.fetch(:password))
    end

    if spec[:form]
      request.set_form_data(spec[:form])
    else
      request.body = spec.fetch(:body)
    end

    http.request(request)
  end

  private

  def provider_for(key)
    case key
    when "resend" then Providers::Resend
    when "brevo" then Providers::Brevo
    when "sendgrid" then Providers::Sendgrid
    when "mailgun" then Providers::Mailgun
    else
      raise ArgumentError, "Unsupported email API provider: #{key.presence || '(blank)'}"
    end
  end

  def build_payload(mail)
    from_addr = extract_address(mail[:from])
    from_email = settings[:from].presence || from_addr&.address
    raise ArgumentError, "Email from address is missing" if from_email.blank?

    to = Array(mail.to).flat_map { |addr| normalize_recipients(addr) }
    raise ArgumentError, "Email recipients are missing" if to.empty?

    html = html_body(mail)
    text = text_body(mail)
    if html.blank? && text.blank?
      text = mail.body.decoded.to_s
    end

    Payload.new(
      from_email: from_email,
      from_name: from_addr&.display_name.presence || settings[:sender_name].presence,
      to: to,
      subject: mail.subject.to_s,
      html: html,
      text: text,
      reply_to: extract_address(mail[:reply_to])&.address
    )
  end

  def normalize_recipients(addr)
    case addr
    when Mail::Address
      [ recipient_hash(addr) ]
    when String
      Mail::AddressList.new(addr).addresses.filter_map { |a| recipient_hash(a) if a.address.present? }
    else
      []
    end
  end

  def recipient_hash(addr)
    { email: addr.address, name: addr.display_name.presence }.compact
  end

  def extract_address(field)
    return nil if field.blank?

    list = field.respond_to?(:addrs) ? field.addrs : Mail::AddressList.new(field.to_s).addresses
    list.first
  rescue Mail::Field::ParseError, ArgumentError
    nil
  end

  def html_body(mail)
    part = mail.html_part
    return part.body.decoded if part

    mail.content_type.to_s.include?("text/html") ? mail.body.decoded : nil
  end

  def text_body(mail)
    part = mail.text_part
    return part.body.decoded if part

    mail.content_type.to_s.include?("text/plain") ? mail.body.decoded : nil
  end

  # Provider adapters: each returns a request spec Hash for HttpEmailDeliveryMethod.perform.
  module Providers
    module Resend
      module_function

      def build(api_key:, payload:, settings: {})
        body = {
          from: format_from(payload),
          to: payload.to.map { |r| r[:email] },
          subject: payload.subject
        }
        body[:html] = payload.html if payload.html.present?
        body[:text] = payload.text if payload.text.present?
        body[:reply_to] = payload.reply_to if payload.reply_to.present?

        {
          uri: URI("https://api.resend.com/emails"),
          headers: {
            "Authorization" => "Bearer #{api_key}",
            "Content-Type" => "application/json",
            "Accept" => "application/json"
          },
          body: JSON.generate(body)
        }
      end

      def format_from(payload)
        if payload.from_name.present?
          "#{payload.from_name} <#{payload.from_email}>"
        else
          payload.from_email
        end
      end
    end

    module Brevo
      module_function

      def build(api_key:, payload:, settings: {})
        sender = { email: payload.from_email }
        sender[:name] = payload.from_name if payload.from_name.present?

        body = {
          sender: sender,
          to: payload.to.map { |r| { email: r[:email] }.tap { |h| h[:name] = r[:name] if r[:name] } },
          subject: payload.subject
        }
        body[:htmlContent] = payload.html if payload.html.present?
        body[:textContent] = payload.text if payload.text.present?
        body[:replyTo] = { email: payload.reply_to } if payload.reply_to.present?

        {
          uri: URI("https://api.brevo.com/v3/smtp/email"),
          headers: {
            "api-key" => api_key,
            "Content-Type" => "application/json",
            "Accept" => "application/json"
          },
          body: JSON.generate(body)
        }
      end
    end

    module Sendgrid
      module_function

      def build(api_key:, payload:, settings: {})
        from = { email: payload.from_email }
        from[:name] = payload.from_name if payload.from_name.present?

        content = []
        content << { type: "text/plain", value: payload.text } if payload.text.present?
        content << { type: "text/html", value: payload.html } if payload.html.present?
        content << { type: "text/plain", value: "" } if content.empty?

        body = {
          personalizations: [ {
            to: payload.to.map { |r| { email: r[:email] }.tap { |h| h[:name] = r[:name] if r[:name] } }
          } ],
          from: from,
          subject: payload.subject,
          content: content
        }
        body[:reply_to] = { email: payload.reply_to } if payload.reply_to.present?

        {
          uri: URI("https://api.sendgrid.com/v3/mail/send"),
          headers: {
            "Authorization" => "Bearer #{api_key}",
            "Content-Type" => "application/json"
          },
          body: JSON.generate(body)
        }
      end
    end

    module Mailgun
      module_function

      def build(api_key:, payload:, settings: {})
        domain = settings[:domain].presence || payload.from_email.to_s.split("@", 2).last
        raise ArgumentError, "Mailgun domain is missing (set From address with a domain)" if domain.blank?

        from = if payload.from_name.present?
          "#{payload.from_name} <#{payload.from_email}>"
        else
          payload.from_email
        end

        form = {
          "from" => from,
          "to" => payload.to.map { |r|
            r[:name].present? ? "#{r[:name]} <#{r[:email]}>" : r[:email]
          }.join(", "),
          "subject" => payload.subject
        }
        form["text"] = payload.text if payload.text.present?
        form["html"] = payload.html if payload.html.present?
        form["h:Reply-To"] = payload.reply_to if payload.reply_to.present?

        {
          uri: URI("https://api.mailgun.net/v3/#{domain}/messages"),
          headers: {},
          basic_auth: { user: "api", password: api_key },
          form: form
        }
      end
    end
  end
end
