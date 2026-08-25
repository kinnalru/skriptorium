# frozen_string_literal: true

require 'faraday'

module Skriptorium
  module Blogger
    # Publishes articles to a Blogger blog via the Blogger v3 API
    # using OAuth2 client credentials and a refresh token.
    class Destination < BaseDestination
      API_BASE = 'https://www.googleapis.com/blogger/v3'
      TOKEN_URL = 'https://oauth2.googleapis.com/token'

      def initialize(config)
        super
        @blog_id = config['blog_id']
        @api_key = config['api_key']
        @client_id = config['client_id']
        @client_secret = config['client_secret']
        @refresh_token = config['refresh_token']
      end

      def exists?(article, force: false)
        response = with_cache(:articles, force: force) do
          with_client(url: API_BASE) do |client|
            client.get("blogs/#{@blog_id}/posts", {
                         'key' => @api_key,
                         'fetchBodies' => 'false',
                         'maxResults' => 50
                       })
          end
        end

        return false unless response.success?

        items = JSON.parse(response.body)['items'] || []

        articles = items.map(&:with_indifferent_access).map(&self.class.method(:to_article))

        articles.any? do |a|
          article.same?(a)
        end
      end

      def publish(article)
        access_token = refresh_access_token
        html_content = article.to_html

        client = Faraday.new(url: API_BASE) do |builder|
          builder.headers['Authorization'] = "Bearer #{access_token}"
          builder.headers['Content-Type'] = 'application/json'
          builder.adapter Faraday.default_adapter
        end

        payload = {
          'kind' => 'blogger#post',
          'blog' => { 'id' => @blog_id },
          'title' => article.title,
          'content' => html_content
        }
        payload['labels'] = article.tags if article.tags&.any?

        response = client.post("blogs/#{@blog_id}/posts", JSON.generate(payload))

        raise "Blogger publish error: #{response.status} - #{response.body}" unless response.success?

        post = JSON.parse(response.body)
        puts "  Published to Blogger: #{post['url']}"
      end

      private

      def refresh_access_token
        response = Faraday.post(TOKEN_URL, {
                                  'grant_type' => 'refresh_token',
                                  'refresh_token' => @refresh_token,
                                  'client_id' => @client_id,
                                  'client_secret' => @client_secret
                                })

        raise "Blogger OAuth refresh error: #{response.status} - #{response.body}" unless response.success?

        JSON.parse(response.body)['access_token']
      end

      def with_client(*args, **kwargs, &block)
        Faraday.new(*args, **kwargs) do |builder|
          builder.headers['key'] = @api_key
          builder.adapter Faraday.default_adapter
        end.then(&block)
      end

      def self.to_article(item)
        Article.new(
          id: item['id'].to_s,
          title: item['title'],
          published_at: Article.parse_date(item['published']),
          markdown: false
        )
      end
    end
  end
end
