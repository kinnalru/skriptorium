# frozen_string_literal: true

require 'faraday'
require_relative 'html'

module Skriptorium
  module Teletype
    # Fetches articles from a teletype.media blog via its public API.
    class Source < BaseSource
      BASE_URL = 'https://teletype.media'
      PAGE_SIZE = 10

      USER_AGENT = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) ' \
                   'Chrome/150.0.0.0 Safari/537.36'

      def initialize(config)
        super
        @url = normalize_blog_url(config['url'])
        @uri = @url[%r{/(@[\w.-]+)\z}i, 1].delete('@')
      end

      def fetch
        Enumerator.new do |y|
          last_article = 0

          loop do
            items = fetch_articles_page(last_article)
            break if items.empty?

            yield_articles(items, y)
            last_article = items.last['id']
            break if items.length < PAGE_SIZE
          end
        end
      end

      def self.to_article(item, html, blog_uri = nil)
        Article.new(**article_attrs(item, html, blog_uri))
      end

      def self.article_attrs(item, html, blog_uri)
        {
          id: item['id'].to_s,
          title: Html.title(html) || item['title'],
          content: Html.content(html),
          tags: (Html.section(html) + Html.tags(html)).uniq,
          canonical_url: Html.canonical_url(html) || fallback_url(item, blog_uri),
          published_at: published_at(item, html),
          html: true
        }
      end

      def self.published_at(item, html)
        Article.parse_date(Html.published_at(html)) || Article.parse_date(item['published_at'])
      end

      def self.fallback_url(item, blog_uri)
        "https://teletype.media/@#{blog_uri}/#{item['uri']}"
      end

      private

      def normalize_blog_url(url)
        if url.nil? || url.strip.empty?
          raise 'Teletype: `url` must be set to the full blog path, e.g. https://teletype.media/@jerry_ru'
        end

        normalized = url.strip.sub(%r{/+\z}, '')
        unless normalized =~ %r{\Ahttps?://[^/]+/@[\w.-]+\z}i
          raise "Teletype: invalid blog url #{url.inspect}, expected https://teletype.media/@<uri>"
        end

        normalized
      end

      def yield_articles(items, yielder)
        items.each do |item|
          article = build_article(item)
          yielder << article if article
        end
      end

      def article_url(item)
        "#{@url}/#{item['uri']}"
      end

      def build_article(item)
        html = fetch_article_page(item)
        self.class.to_article(item, html, @uri)
      rescue StandardError => e
        warn "  [WARN] Teletype: failed to fetch article #{item['id']}: #{e.class} #{e.message}"
        nil
      end

      def fetch_articles_page(last_article)
        response = with_client do |client|
          client.get("api/blogs/uri/#{@uri}/articles",
                     { limit: PAGE_SIZE, last_article: last_article },
                     { 'Accept' => 'application/json' })
        end
        raise "Teletype API error: #{response.status} - #{response.body}" unless response.success?

        JSON.parse(response.body)['articles'] || []
      end

      def fetch_article_page(item)
        url = article_url(item)
        response = with_client { |client| client.get(url) }
        raise "Teletype error fetching #{url}: #{response.status}" unless response.success?

        response.body.force_encoding('UTF-8')
      end

      def with_client(&block)
        (@client ||= Faraday.new(url: BASE_URL) do |builder|
          builder.headers['User-Agent'] = USER_AGENT
          builder.adapter Faraday.default_adapter
        end).then(&block)
      end
    end
  end
end
