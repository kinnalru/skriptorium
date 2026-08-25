# frozen_string_literal: true

require 'faraday'

module Skriptorium
  module DevTo
    # Fetches articles authored by a dev.to user (via API key or public username).
    class Source < BaseSource
      BASE_URL = 'https://dev.to/api/'
      PAGE_SIZE = 20

      def initialize(config)
        super
        @username = config['username']
        @api_key = config['api_key']
      end

      # Lazily yields all articles, iterating every API page.
      # The caller is responsible for limiting the stream.
      def fetch
        Enumerator.new do |y|
          page = 1

          loop do
            items = fetch_items_page(page)
            break if items.empty?

            yield_articles(items, y)
            page += 1
            break if items.length < PAGE_SIZE
          end
        end
      end

      def self.to_article(item)
        Article.new(
          id: item['id'].to_s,
          title: item['title'],
          content: item['body_markdown'],
          tags: item['tags'] || item['tag_list'] || [],
          canonical_url: item['canonical_url'] || item['url'],
          published_at: Article.parse_date(item['published_at'] || item['published_timestamp']),
          cover_image: item['cover_image'],
          slug: item['slug'],
          markdown: true
        )
      end

      private

      def yield_articles(items, yielder)
        items.each do |item|
          article = build_article(item)
          yielder << article if article
        end
      end

      def fetch_items_page(page)
        if @api_key
          fetch_page('articles/me.json', page)
        else
          fetch_page('articles.json', page, 'username' => @username)
        end
      end

      def fetch_page(path, page, params = {})
        response = with_client do |client|
          client.get(path, params.merge('per_page' => PAGE_SIZE, 'page' => page))
        end
        raise "Dev.to API error: #{response.status} - #{response.body}" unless response.success?

        JSON.parse(response.body)
      end

      # List items from the public endpoint carry no body, so each article
      # is fetched individually; /me items are already complete.
      def build_article(item)
        full = @api_key ? item : fetch_article(item['id'])
        self.class.to_article(full)
      rescue StandardError => e
        warn "  [WARN] Dev.to: failed to fetch article #{item['id']}: #{e.class} #{e.message}"
        nil
      end

      def fetch_article(id)
        response = with_client { |client| client.get("articles/#{id}.json") }
        raise "Dev.to API error fetching article #{id}: #{response.status}" unless response.success?

        JSON.parse(response.body)
      end

      def with_client(&block)
        (@client ||= Faraday.new(url: BASE_URL) do |builder|
          builder.headers['api-key'] = @api_key if @api_key
          builder.adapter Faraday.default_adapter
        end).then(&block)
      end
    end
  end
end
