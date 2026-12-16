module Newsletter
  # IP-based signup rate limit via Rails.cache (no local subscriber table).
  class RateLimit
    LIMIT = 8
    WINDOW = 1.hour

    def self.limited?(ip_address)
      return false if ip_address.blank?

      key = cache_key(ip_address)
      count = Rails.cache.read(key).to_i
      count >= LIMIT
    end

    def self.record!(ip_address)
      return if ip_address.blank?

      key = cache_key(ip_address)
      count = Rails.cache.read(key).to_i
      Rails.cache.write(key, count + 1, expires_in: WINDOW)
    end

    def self.cache_key(ip_address)
      "newsletter:signup:#{ip_address}"
    end
    private_class_method :cache_key
  end
end
