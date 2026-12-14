require "erb"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"
require "zlib"

module CambrixAPI
  module PodcastData
    # @api private
    class Core
      TIMEOUT_ERRORS = [Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout].freeze
      CONNECTION_ERRORS = [
        SocketError, IOError, EOFError, SystemCallError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Zlib::Error,
      ].freeze

      attr_reader :base_url, :timeout, :max_retries

      def initialize(api_key: nil, base_url: nil, timeout: DEFAULT_TIMEOUT, max_retries: DEFAULT_MAX_RETRIES)
        key = api_key || ENV.fetch(API_KEY_ENV, nil)
        raise ArgumentError, "Missing API key: pass api_key: or set #{API_KEY_ENV}." if key.nil? || key.empty?
        raise ArgumentError, "The API key has spaces, line breaks or other characters an HTTP header cannot carry." unless key.match?(/\A[\x21-\x7e]+\z/)

        @api_key = key
        @base_url = (base_url || DEFAULT_BASE_URL).sub(%r{/+\z}, "")
        raise ArgumentError, "timeout must be positive." unless timeout.positive?

        @timeout = timeout
        @max_retries = max_retries
        @user_agent = "#{USER_AGENT_PREFIX}/#{VERSION} ruby/#{RUBY_VERSION}"
      end

      def inspect
        "#<#{self.class.name} base_url=#{base_url.inspect}>"
      end

      # @api private
      def request(method, path, query: nil, body: nil)
        uri = build_uri(path, query)
        payload = body && JSON.generate(body.compact)
        redirected = false
        attempt = 0
        loop do
          begin
            response, body = perform(method, uri, payload)
          rescue APIConnectionError
            raise unless attempt < max_retries

            sleep(backoff(attempt))
            attempt += 1
            next
          end
          status = response.code.to_i
          if status == 308 && !redirected && response["location"]
            target = URI.join("#{base_url}/", response["location"])
            base = URI(base_url)
            if [target.scheme, target.host, target.port] == [base.scheme, base.host, base.port]
              uri = target
              redirected = true
              next
            end
          end
          return parse_success(status, response, body) if status.between?(200, 299)

          parsed = parse_error_body(body)
          headers = response.each_header.to_h
          error = PodcastData.error_from_response(status, parsed, headers)
          if retryable?(error) && attempt < max_retries
            wait = retry_after(response["retry-after"])
            raise error if wait && wait > RETRY_AFTER_CAP_SECONDS

            sleep(wait || backoff(attempt))
            attempt += 1
            next
          end
          raise error
        end
      end

      private

      def serialize(value)
        case value
        when true then "true"
        when false then "false"
        when Array then value.map { |item| serialize(item) }.join(",")
        else value.to_s
        end
      end

      def build_uri(path, query)
        pairs = (query || {}).reject { |_name, value| value.nil? || value == [] }.map { |name, value| [name.to_s, serialize(value)] }
        uri = URI("#{base_url}#{path}")
        uri.query = URI.encode_www_form(pairs) unless pairs.empty?
        uri
      end

      def perform(method, uri, payload)
        request = (method == :post ? Net::HTTP::Post : Net::HTTP::Get).new(uri)
        request["X-API-KEY"] = @api_key
        request["Accept"] = "application/json"
        request["User-Agent"] = @user_agent
        if payload
          request["Content-Type"] = "application/json"
          request.body = payload
        end
        deadline = monotonic + timeout
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = uri.scheme == "https"
        http.open_timeout = timeout
        http.read_timeout = timeout
        http.write_timeout = timeout
        http.max_retries = 0
        body = +""
        response = http.start do |connection|
          connection.request(request) do |started|
            expected = started["content-encoding"].nil? ? started.content_length : nil
            connection.read_timeout = remaining(deadline)
            started.read_body do |chunk|
              body << chunk
              connection.read_timeout = remaining(deadline)
            end
            raise EOFError, "response body ended early" if expected && body.bytesize < expected
          end
        end
        [response, body]
      rescue *TIMEOUT_ERRORS
        raise APITimeoutError
      rescue *CONNECTION_ERRORS
        raise APIConnectionError
      end

      def monotonic
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def remaining(deadline)
        left = deadline - monotonic
        raise Net::ReadTimeout if left <= 0

        left
      end

      def parse_success(status, response, body)
        JSON.parse(body, symbolize_names: true)
      rescue JSON::ParserError
        raise APIError.new(status, nil, response.each_header.to_h, "The API sent a response that is not valid JSON.")
      end

      def parse_error_body(text)
        parsed = JSON.parse(text.to_s, symbolize_names: true)
        parsed.is_a?(Hash) ? parsed : nil
      rescue JSON::ParserError
        nil
      end

      def retryable?(error)
        return error.code != "quota_exceeded" if error.status == 429

        error.status == 408 || error.status >= 500
      end

      def retry_after(value)
        return nil if value.nil? || value.empty?
        return [Float(value), 0.0].max if value.match?(/\A-?\d+(\.\d+)?\z/)

        [Time.httpdate(value) - Time.now, 0.0].max
      rescue ArgumentError
        nil
      end

      def backoff(attempt)
        [0.5 * (2**attempt), 8.0].min * (1 - (rand * 0.25))
      end
    end
  end
end
