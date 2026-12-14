require "erb"

module CambrixAPI
  module PodcastData
    class Podcasts
      def initialize(core)
        @core = core
      end

      def inspect
        "#<#{self.class.name}>"
      end

      # Find a podcast by feed URL, podcast GUID, Apple Podcasts id or feed id. Pass exactly one
      # identifier. Returns the same podcast object as podcast detail, always the canonical podcast,
      # with meta describing how it matched. Costs one request.
      #
      # @param feed_url [String, nil] An http(s) RSS feed URL. Matched exactly, then against the
      #   feed's redirect target, then http/https, www and trailing-slash variants, then ignoring
      #   letter case when that leaves one podcast.
      # @param podcast_guid [String, nil] The Podcasting 2.0 <podcast:guid>.
      # @param itunes_id [Integer, nil] An Apple Podcasts id, the number in an Apple Podcasts link
      #   (…/id152249110).
      # @param feed_id [String, nil] One of our feed ids (`feed_…`), from podcast.feeds.
      # @return [Hash] { data:, meta: }
      def lookup(feed_url: nil, podcast_guid: nil, itunes_id: nil, feed_id: nil)
        @core.request(:get, "/v1/podcasts/lookup", query: {
          feed_url: feed_url,
          podcast_guid: podcast_guid,
          itunes_id: itunes_id,
          feed_id: feed_id,
        })
      end

      # Get up to 25 podcasts. Send exactly one of ids, feed_urls, podcast_guids or itunes_ids, up
      # to 25 items. Each item comes back in request order with a status and the same podcast object
      # as podcast detail. Costs one request per call. Starter and above.
      #
      # @param ids [Array<String>, nil] Our podcast ids (`pod_…`).
      # @param feed_urls [Array<String>, nil] RSS feed URLs, matched like /v1/podcasts/lookup.
      # @param podcast_guids [Array<String>, nil] Podcasting 2.0 <podcast:guid> values, matched
      #   like /v1/podcasts/lookup.
      # @param itunes_ids [Array<Integer>, nil] Apple Podcasts ids, matched like
      #   /v1/podcasts/lookup.
      # @return [Hash] { data:, meta: }
      def batch(ids: nil, feed_urls: nil, podcast_guids: nil, itunes_ids: nil)
        @core.request(:post, "/v1/podcasts/batch", body: {
          ids: ids,
          feed_urls: feed_urls,
          podcast_guids: podcast_guids,
          itunes_ids: itunes_ids,
        })
      end

      # Get a podcast. Publisher metadata, every feed with its health, and episode statistics for
      # one podcast. Costs one request.
      #
      # @param podcast_id [String] Podcast id: `pod_` followed by 26 lowercase Crockford base32
      #   characters.
      # @return [Hash]
      def get(podcast_id)
        @core.request(:get, "/v1/podcasts/#{ERB::Util.url_encode(podcast_id)}")[:data]
      end

      # List the episodes of a podcast. Episodes of one podcast, newest or oldest first, with cursor
      # pagination and no depth limit. Merged duplicate episodes are excluded. Costs one request per
      # page.
      #
      # @param podcast_id [String] Podcast id: `pod_` followed by 26 lowercase Crockford base32
      #   characters.
      # @param limit [Integer, nil] Episodes per page, 1–100. Default 20.
      # @param sort ["newest", "oldest", nil] Default `newest`. Episodes without a publication
      #   date come last when sorting newest first and first when sorting oldest first.
      # @param cursor [String, nil] `meta.next_cursor` from the previous page. Only valid with the
      #   same podcast, sort and date filters.
      # @param published_after [String, nil] Only episodes published at or after this RFC 3339
      #   time. Undated episodes are excluded when any date filter is set.
      # @param published_before [String, nil] Only episodes published before this RFC 3339 time.
      # @return [CambrixAPI::PodcastData::Page] items are Hashes
      def list_episodes(
        podcast_id,
        limit: nil,
        sort: nil,
        cursor: nil,
        published_after: nil,
        published_before: nil
      )
        Page.new(lambda { |next_cursor|
          @core.request(:get, "/v1/podcasts/#{ERB::Util.url_encode(podcast_id)}/episodes", query: {
            limit: limit,
            sort: sort,
            cursor: next_cursor || cursor,
            published_after: published_after,
            published_before: published_before,
          })
        }, nil, cursor)
      end
    end

    class Episodes
      def initialize(core)
        @core = core
      end

      def inspect
        "#<#{self.class.name}>"
      end

      # Find an episode by its GUID. Pass the episode guid and exactly one of podcast_id, feed_id or
      # feed_url (GUIDs repeat across podcasts). Returns the same episode object as episode detail.
      # Costs one request.
      #
      # @param guid [String] The episode's RSS <guid>.
      # @param podcast_id [String, nil] Our podcast id (`pod_…`).
      # @param feed_id [String, nil] Our feed id (`feed_…`).
      # @param feed_url [String, nil] An http(s) RSS feed URL. Matched exactly, then against the
      #   feed's redirect target, then http/https, www and trailing-slash variants, then ignoring
      #   letter case when that leaves one podcast.
      # @return [Hash] { data:, meta: }
      def lookup(guid:, podcast_id: nil, feed_id: nil, feed_url: nil)
        @core.request(:get, "/v1/episodes/lookup", query: {
          guid: guid,
          podcast_id: podcast_id,
          feed_id: feed_id,
          feed_url: feed_url,
        })
      end

      # List the latest episodes across podcasts. Newest first, across every podcast or up to 100
      # you name, with the same filters as search. Episodes dated more than an hour ahead are left
      # out. Costs one request per page.
      #
      # @param podcast_id [Array<String>, nil] Only these podcasts, up to 100 comma-separated pod_
      #   ids. With podcast_id there is no age limit; without it, episodes from the last 30 days.
      # @param limit [Integer, nil] Episodes per page, 1–100. Default 20.
      # @param cursor [String, nil] `meta.next_cursor` from the previous page; only valid with the
      #   same filters. Episodes published while you page do not shift pages.
      # @param language [Array<String>, nil] Comma list of language codes, e.g. en,es.
      # @param explicit [Boolean, nil] true: only explicit; false: only not explicit.
      # @param category [Array<String>, nil] Comma list of category slugs from /v1/categories; a
      #   parent includes its children.
      # @param published_after [String, nil] At or after this time. Without podcast_id, no earlier
      #   than 30 days ago.
      # @param published_before [String, nil] Exclusive.
      # @param duration_min [Integer, nil] Seconds.
      # @param duration_max [Integer, nil] Seconds.
      # @param episode_type ["full", "trailer", "bonus", nil] Only episodes of this
      #   itunes:episodeType.
      # @param has_transcript [Boolean, nil] Only episodes with a publisher transcript.
      # @return [CambrixAPI::PodcastData::Page] items are Hashes
      def list_latest(
        podcast_id: nil,
        limit: nil,
        cursor: nil,
        language: nil,
        explicit: nil,
        category: nil,
        published_after: nil,
        published_before: nil,
        duration_min: nil,
        duration_max: nil,
        episode_type: nil,
        has_transcript: nil
      )
        Page.new(lambda { |next_cursor|
          @core.request(:get, "/v1/episodes", query: {
            podcast_id: podcast_id,
            limit: limit,
            cursor: next_cursor || cursor,
            language: language,
            explicit: explicit,
            category: category,
            published_after: published_after,
            published_before: published_before,
            duration_min: duration_min,
            duration_max: duration_max,
            episode_type: episode_type,
            has_transcript: has_transcript,
          })
        }, nil, cursor)
      end

      # Get up to 25 episodes. Up to 25 episode ids. Each comes back in request order with a status
      # and the same episode object as episode detail. Costs one request per call. Starter and
      # above.
      #
      # @param ids [Array<String>] Our episode ids (`ep_…`).
      # @return [Hash] { data:, meta: }
      def batch(ids:)
        @core.request(:post, "/v1/episodes/batch", body: { ids: ids })
      end

      # Get an episode. One episode with its podcast summary, people, funding, alternate media,
      # chapters link and transcript metadata. Costs one request.
      #
      # @param episode_id [String] Episode id: `ep_` followed by 26 lowercase Crockford base32
      #   characters.
      # @return [Hash]
      def get(episode_id)
        @core.request(:get, "/v1/episodes/#{ERB::Util.url_encode(episode_id)}")[:data]
      end
    end

    class Categories
      def initialize(core)
        @core = core
      end

      def inspect
        "#<#{self.class.name}>"
      end

      # List categories. Every category slug that podcasts carry and the category filters accept.
      # Needs an API key; not billed.
      #
      # @return [Array<Hash>]
      def list
        @core.request(:get, "/v1/categories")[:data]
      end
    end

    class Transcripts
      def initialize(core)
        @core = core
      end

      def inspect
        "#<#{self.class.name}>"
      end

      # Get a transcript. Transcript metadata, and with include=segments its parsed text with
      # timings and speakers. Costs one request.
      #
      # @param transcript_id [String] Transcript id: `tr_` followed by 26 lowercase Crockford
      #   base32 characters.
      # @param include ["segments", nil] `segments` returns the parsed text.
      # @return [Hash]
      def get(transcript_id, include: nil)
        @core.request(:get, "/v1/transcripts/#{ERB::Util.url_encode(transcript_id)}", query: { include: include })[:data]
      end
    end

    # PodcastDataAPI client. Create one and reuse it.
    #
    # @example
    #   client = CambrixAPI::PodcastData::Client.new(api_key: ENV["PODCASTDATA_API_KEY"])
    class Client < Core
      attr_reader :podcasts, :episodes, :categories, :transcripts

      # @param api_key [String, nil] defaults to the PODCASTDATA_API_KEY environment variable
      # @param base_url [String, nil]
      # @param timeout [Float] seconds per attempt
      # @param max_retries [Integer] retries after connection errors, timeouts, 408, 429 rate limits and 5xx responses
      def initialize(api_key: nil, base_url: nil, timeout: DEFAULT_TIMEOUT, max_retries: DEFAULT_MAX_RETRIES)
        super
        @podcasts = Podcasts.new(self)
        @episodes = Episodes.new(self)
        @categories = Categories.new(self)
        @transcripts = Transcripts.new(self)
      end

      # Search podcasts or episodes. Full-text search with filters. Results are the same objects as
      # detail plus `highlight`; podcast names are spelling-corrected. Costs one request, including
      # zero results. Search has its own rate limit, shared by all your keys, on top of the per-key
      # limit.
      #
      # @param q [String] Search text. Every word must match; if nothing does, about 60% of the
      #   words must (meta.matched says which). Quote "a phrase" to require it.
      # @param type ["episode", "podcast", nil] Default episode. One type per call. To find
      #   episodes with a person, search episodes for their name, e.g. q="jane doe".
      # @param only_in [Array<String>, nil] Comma list of fields to search. Episodes: title,
      #   description, people. Podcasts: title, author, people. Default: all. Applies to
      #   type=episode,podcast; any other type returns 400 unsupported_parameter.
      # @param sort ["relevance", "newest", nil] Default relevance. Applies to
      #   type=episode,podcast; any other type returns 400 unsupported_parameter.
      # @param limit [Integer, nil] Results per page, 1–100. Default 20. Results end at 1,000
      #   deep.
      # @param cursor [String, nil] `meta.next_cursor` from the previous page; only valid for the
      #   same search.
      # @param language [Array<String>, nil] Comma list of language codes, e.g. en,es. Applies to
      #   type=episode,podcast; any other type returns 400 unsupported_parameter.
      # @param explicit [Boolean, nil] true: only explicit; false: only not explicit. Applies to
      #   type=episode,podcast; any other type returns 400 unsupported_parameter.
      # @param category [Array<String>, nil] Comma list of category slugs from /v1/categories.
      #   Applies to type=episode,podcast; any other type returns 400 unsupported_parameter.
      # @param published_after [String, nil] Episodes: published at or after. Podcasts: latest
      #   episode at or after. Applies to type=episode,podcast; any other type returns 400
      #   unsupported_parameter.
      # @param published_before [String, nil] Exclusive. Applies to type=episode,podcast; any
      #   other type returns 400 unsupported_parameter.
      # @param duration_min [Integer, nil] Seconds. Applies to type=episode; any other type
      #   returns 400 unsupported_parameter.
      # @param duration_max [Integer, nil] Seconds. Applies to type=episode; any other type
      #   returns 400 unsupported_parameter.
      # @param episode_type ["full", "trailer", "bonus", nil] Only episodes of this
      #   itunes:episodeType. Applies to type=episode; any other type returns 400
      #   unsupported_parameter.
      # @param has_transcript [Boolean, nil] Only episodes with a publisher transcript. Applies to
      #   type=episode; any other type returns 400 unsupported_parameter.
      # @param podcast_id [Array<String>, nil] Only these podcasts, up to 5 pod_ ids. Applies to
      #   type=episode; any other type returns 400 unsupported_parameter.
      # @param exclude_podcast_id [Array<String>, nil] Not these podcasts, up to 5 pod_ ids.
      #   Applies to type=episode; any other type returns 400 unsupported_parameter.
      # @param unique_podcasts [Boolean, nil] At most one episode per podcast. Applies to
      #   type=episode; any other type returns 400 unsupported_parameter.
      # @param episode_count_min [Integer, nil] Podcasts with at least this many episodes. Applies
      #   to type=podcast; any other type returns 400 unsupported_parameter.
      # @param episode_count_max [Integer, nil] Podcasts with at most this many episodes. Applies
      #   to type=podcast; any other type returns 400 unsupported_parameter.
      # @param active [Boolean, nil] Only podcasts whose feed currently works. Applies to
      #   type=podcast; any other type returns 400 unsupported_parameter.
      # @return [CambrixAPI::PodcastData::Page] items are Hashes discriminated by :object
      def search(
        q:,
        type: nil,
        only_in: nil,
        sort: nil,
        limit: nil,
        cursor: nil,
        language: nil,
        explicit: nil,
        category: nil,
        published_after: nil,
        published_before: nil,
        duration_min: nil,
        duration_max: nil,
        episode_type: nil,
        has_transcript: nil,
        podcast_id: nil,
        exclude_podcast_id: nil,
        unique_podcasts: nil,
        episode_count_min: nil,
        episode_count_max: nil,
        active: nil
      )
        Page.new(lambda { |next_cursor|
          self.request(:get, "/v1/search", query: {
            q: q,
            type: type,
            only_in: only_in,
            sort: sort,
            limit: limit,
            cursor: next_cursor || cursor,
            language: language,
            explicit: explicit,
            category: category,
            published_after: published_after,
            published_before: published_before,
            duration_min: duration_min,
            duration_max: duration_max,
            episode_type: episode_type,
            has_transcript: has_transcript,
            podcast_id: podcast_id,
            exclude_podcast_id: exclude_podcast_id,
            unique_podcasts: unique_podcasts,
            episode_count_min: episode_count_min,
            episode_count_max: episode_count_max,
            active: active,
          })
        }, nil, cursor)
      end
    end
  end
end
