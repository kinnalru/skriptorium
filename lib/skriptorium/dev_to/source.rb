require 'faraday'

module Skriptorium
  module DevTo
    class Source < BaseSource
      def initialize(config)
        super
        @username = config['username']
        @api_key = config['api_key']
      end

      def fetch
        items = if @api_key
                  fetch_me_articles
                else
                  fetch_public_articles
                end

        Enumerator.new do |y|
          items.each do |item|
            y << self.class.to_article(item)
          end
        end
      end

      private

      def fetch_me_articles
        client = Faraday.new(url: 'https://dev.to/api/') do |builder|
          builder.headers['api-key'] = @api_key
          builder.adapter Faraday.default_adapter
        end

        response = client.get('articles/me.json', { 'per_page' => 20 })

        raise "Dev.to API error: #{response.status} - #{response.body}" unless response.success?

        JSON.parse(response.body)
      end

      def fetch_public_articles
        client = Faraday.new(url: 'https://dev.to/api/')

        list_response = client.get('articles.json', { 'username' => @username, 'per_page' => 20 })
        raise "Dev.to API error: #{list_response.status} - #{list_response.body}" unless list_response.success?

        list = JSON.parse(list_response.body)
        list.map do |item|
          full_response = client.get("articles/#{item['id']}.json")
          raise "Dev.to API error fetching article #{item['id']}: #{full_response.status}" unless full_response.success?

          JSON.parse(full_response.body)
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
    end
  end
end
