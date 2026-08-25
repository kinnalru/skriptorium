# frozen_string_literal: true

require 'faraday'
require 'reverse_markdown'

module Skriptorium
  module RSS
    # Fetches articles from a generic RSS/Atom feed.
    class Source < BaseSource
      def initialize(config)
        super
        @url = config['url']
      end

      def fetch
        client = Faraday.new
        response = client.get(@url)
        raise "RSS fetch error: #{response.status} - #{response.body}" unless response.success?

        feed = ::RSS::Parser.parse(response.body)

        Enumerator.new do |y|
          feed.items.each do |item|
            y << self.class.to_article(item)
          end
        end
      end

      def self.to_article(item)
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
          tags: [],
          canonical_url: item.link,
          published_at: Article.parse_date(item.pubDate || item.dc_date),
          cover_image: nil,
          slug: nil,
          markdown: false,
          html: true
        )
      end
    end
  end
end
