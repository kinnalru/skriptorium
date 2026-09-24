# frozen_string_literal: true

require 'faraday'
require 'rexml/document'
require 'reverse_markdown'

module Skriptorium
  module RSS
    # Fetches articles from a generic RSS/Atom feed.
    # Follows RFC 5005 style pagination via <atom:link rel="next"> links.
    class Source < BaseSource
      ATOM_NS = 'http://www.w3.org/2005/Atom'
      DEFAULT_MAX_PAGES = 100
      NEXT_LINK_XPATHS = [
        "/rss/channel/atom:link[@rel='next']/@href",
        "/atom:feed/atom:link[@rel='next']/@href",
        "//atom:link[@rel='next']/@href"
      ].freeze
      ITEM_BLOCK_RX = %r{<item(?:\s[^>]*)?>(.*?)</item>}mi
      TT_HASHTAG_RX = %r{<tt:hashtag[^>]*>([^<]*)</tt:hashtag>}mi

      def initialize(config)
        super
        @url = config['url']
        @max_pages = config['max_pages'] || DEFAULT_MAX_PAGES
      end

      def fetch
        client = Faraday.new
        url = @url
        visited = {}
        pages = 0

        Enumerator.new do |y|
          while url
            response = client.get(url)
            raise "RSS fetch error: #{response.status} - #{response.body}" unless response.success?

            feed = ::RSS::Parser.parse(response.body)

            hashtags = self.class.item_hashtags(response.body)
            feed.items.each_with_index do |item, index|
              y << self.class.to_article(item, hashtags[index] || [])
            end

            visited[url] = true
            pages += 1
            url = (self.class.next_page_url(response.body, url) if pages < @max_pages)
            url = nil if url && visited[url]
          end
        end
      end

      # @param body [String] raw feed XML
      # @param base_url [String] URL of the current page, used to resolve relative links
      # @return [String, nil] absolute URL of the next page or nil
      def self.next_page_url(body, base_url)
        doc = REXML::Document.new(body)
        href = NEXT_LINK_XPATHS.filter_map do |xpath|
          node = REXML::XPath.first(doc, xpath, 'atom' => ATOM_NS)
          node&.to_s&.strip
        end.first
        return nil if href.nil? || href.empty?

        URI.join(base_url, href).to_s
      rescue REXML::ParseException, URI::InvalidURIError, ArgumentError
        nil
      end

      # Extracts <tt:hashtag> values per <item> block, preserving item order.
      # @param body [String] raw feed XML
      # @return [Array<Array<String>>]
      def self.item_hashtags(body)
        body.scan(ITEM_BLOCK_RX).map do |fragment|
          fragment[0].scan(TT_HASHTAG_RX).flatten.map(&:strip).reject(&:empty?)
        end
      end

      def self.to_article(item, extra_tags = [])
        content = if item.respond_to?(:content_encoded) && item.content_encoded
                    item.content_encoded
                  elsif item.respond_to?(:description) && item.description
                    item.description
                  else
                    ''
                  end

        Article.new(
          id: item.guid&.content || item.link,
          title: item.title,
          content: content,
          tags: (item_tags(item) + extra_tags).uniq,
          canonical_url: item.link,
          published_at: Article.parse_date(item.pubDate || item.dc_date),
          cover_image: nil,
          slug: nil,
          markdown: false,
          html: true
        )
      end

      # Tags from <category> elements of an RSS item.
      # @return [Array<String>]
      def self.item_tags(item)
        return [] unless item.respond_to?(:categories)

        item.categories.filter_map do |category|
          value = category.respond_to?(:content) ? category.content : category.to_s
          value&.strip
        end
      end
    end
  end
end
