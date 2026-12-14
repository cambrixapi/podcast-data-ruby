module CambrixAPI
  module PodcastData
    DEFAULT_BASE_URL = "https://api.podcastdataapi.com".freeze
    DEFAULT_TIMEOUT = 60.0
    DEFAULT_MAX_RETRIES = 2
    RETRY_AFTER_CAP_SECONDS = 60.0
    API_KEY_ENV = "PODCASTDATA_API_KEY".freeze
    USER_AGENT_PREFIX = "CambrixAPI-Podcast".freeze
  end
end
