require "net/http"
require "uri"
require "json"
require "cgi"

module Newsletter
  # Generic HTTP subscribe: render URL/body/auth templates, call any provider endpoint.
  class HttpSubscribe
    ALLOWED_METHODS = %w[POST PUT PATCH].freeze
    PLACEHOLDERS = {
      "email" => :email,
      "list_id" => :list_id,
      "api_key" => :api_key
    }.freeze

    Result = Struct.new(:ok, :status, :error, keyword_init: true) do
      def success?
        ok
      end
    end

    # Optional callable for tests: ->(**kwargs) { response }
    cattr_accessor :request_handler

    def self.call(email:, settings: SiteSetting.current)
      new(settings).call(email)
    end

    def self.request(**kwargs)
      if request_handler
        request_handler.call(**kwargs)
      else
        default_request(**kwargs)
      end
    end

    def self.default_request(url:, method:, body:, auth_header:, auth_value:)
      uri = URI.parse(url)
      raise ArgumentError, "Newsletter API URL must be http(s)" unless uri.is_a?(URI::HTTP)

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 8
      http.read_timeout = 12

      request_class = {
        "POST" => Net::HTTP::Post,
        "PUT" => Net::HTTP::Put,
        "PATCH" => Net::HTTP::Patch
      }.fetch(method)

      request = request_class.new(uri)
      request["Content-Type"] = "application/json"
      request[auth_header] = auth_value if auth_value.present?
      request.body = body
      http.request(request)
    end

    def initialize(settings)
      @settings = settings
    end

    def call(email)
      return not_configured unless @settings.newsletter_configured?

      normalized = email.to_s.strip.downcase
      return invalid_email unless normalized.match?(URI::MailTo::EMAIL_REGEXP)

      method = @settings.newsletter_http_method.to_s.upcase
      return failure("Unsupported HTTP method") unless ALLOWED_METHODS.include?(method)

      vars = {
        email: normalized,
        list_id: @settings.newsletter_list_id.to_s,
        api_key: @settings.newsletter_api_key.to_s
      }

      url = render_template(
        SiteSetting.normalize_newsletter_api_url(@settings.newsletter_api_url),
        vars,
        escape: :uri
      )
      body = render_template(@settings.newsletter_json_body, vars, escape: :json)
      auth_header = @settings.newsletter_auth_header.to_s.strip.presence || "Authorization"
      auth_value = render_template(
        @settings.newsletter_auth_value_template.presence || "Bearer {{api_key}}",
        vars,
        escape: :none
      )

      begin
        JSON.parse(body)
      rescue JSON::ParserError
        return failure("Newsletter JSON body template is not valid JSON")
      end

      response = self.class.request(url: url, method: method, body: body, auth_header: auth_header, auth_value: auth_value)
      if response.code.to_i.between?(200, 299)
        Result.new(ok: true, status: :success, error: nil)
      else
        Result.new(ok: false, status: :error, error: "Provider returned HTTP #{response.code}")
      end
    rescue StandardError => e
      Rails.logger.error("[newsletter] #{e.class}: #{e.message}")
      Result.new(ok: false, status: :error, error: e.message)
    end

    private



    def render_template(template, vars, escape:)
      template.to_s.gsub(/\{\{\s*(email|list_id|api_key)\s*\}\}/) do
        value = vars.fetch(PLACEHOLDERS.fetch(Regexp.last_match(1))).to_s
        case escape
        when :json then JSON.generate(value)[1..-2]
        when :uri then CGI.escape(value)
        else value
        end
      end
    end

    def not_configured
      Result.new(ok: false, status: :error, error: "Newsletter is not configured")
    end

    def invalid_email
      Result.new(ok: false, status: :invalid, error: "Invalid email")
    end

    def failure(message)
      Result.new(ok: false, status: :error, error: message)
    end
  end
end
