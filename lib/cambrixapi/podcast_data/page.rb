module CambrixAPI
  module PodcastData
    # One page of results. Enumerating it walks every item across this page and the ones after it.
    class Page
      include Enumerable

      attr_reader :data, :meta

      def initialize(fetch_page, body = nil, cursor = nil)
        @fetch_page = fetch_page
        @cursor = cursor
        body ||= fetch_page.call(nil)
        @data = body[:data]
        @meta = body[:meta]
      end

      def next_page?
        meta[:has_more] == true && !meta[:next_cursor].nil? && meta[:next_cursor] != @cursor
      end

      def next_page
        raise ArgumentError, "No more pages: check next_page? first." unless next_page?

        Page.new(@fetch_page, @fetch_page.call(meta[:next_cursor]), meta[:next_cursor])
      end

      def each_page
        return enum_for(:each_page) unless block_given?

        page = self
        yield page
        while page.next_page?
          page = page.next_page
          yield page
        end
      end

      def auto_paging_each(&block)
        return enum_for(:auto_paging_each) unless block

        each_page { |page| page.data.each(&block) }
      end

      def each(&block)
        auto_paging_each(&block)
      end

      def to_h
        { data: data, meta: meta }
      end

      def inspect
        "#<#{self.class.name} data=<#{data.length} items> meta=#{meta.inspect}>"
      end
    end
  end
end
