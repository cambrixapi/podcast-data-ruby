module CambrixAPI
  module PodcastData
    class PodcastDataAPIError < StandardError; end

    class APIError < PodcastDataAPIError
      attr_reader :status, :code, :param, :candidates, :headers

      def initialize(status, body, headers, message = nil)
        error = body.is_a?(Hash) && body[:error].is_a?(Hash) ? body[:error] : {}
        @status = status
        @code = error[:code]
        @param = error[:param]
        @candidates = error[:candidates]
        @headers = headers
        super(message || error[:message] || "HTTP #{status}")
      end
    end

    class BadRequestError < APIError; end
    class AuthenticationError < APIError; end
    class PermissionDeniedError < APIError; end
    class NotFoundError < APIError; end
    class ConflictError < APIError; end
    class RateLimitError < APIError; end
    class InternalServerError < APIError; end

    class APIConnectionError < PodcastDataAPIError
      def initialize(message = "Could not connect to the PodcastDataAPI.")
        super
      end
    end

    class APITimeoutError < APIConnectionError
      def initialize(message = "The request timed out.")
        super
      end
    end

    ERRORS_BY_STATUS = {
      400 => BadRequestError,
      401 => AuthenticationError,
      403 => PermissionDeniedError,
      404 => NotFoundError,
      409 => ConflictError,
      429 => RateLimitError,
    }.freeze

    def self.error_from_response(status, body, headers)
      klass = ERRORS_BY_STATUS.fetch(status) { status >= 500 ? InternalServerError : APIError }
      klass.new(status, body, headers)
    end
  end
end
