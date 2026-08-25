# frozen_string_literal: true

require 'faraday'

module Skriptorium
  module DevTo
    # Publishes articles to dev.to via the public Forem API.
    class Destination < BaseDestination
      def initialize(config)
        super
        @api_key = config['api_key']
        @organization_id = config['organization_id']
      end

      def exists?(article, force: false)
        response = with_cache(:articles, force: force) do
          with_client(url: 'https://dev.to/api/') do |client|
            client.get('articles/me.json', { 'per_page' => 20 })
          end
        end

        return false unless response.success?

        articles = JSON.parse(response.body).map(&:with_indifferent_access).map(&DevTo::Source.method(:to_article))

        articles.any? do |a|
          article.same?(a)
        end
      end

      def publish(article)
        raise 'Article already published!' if exists?(article, force: true)

        with_client(url: 'https://dev.to/api/') do |client|
          payload = {
            article: {
              title: article.title,
              body_markdown: article.to_markdown(published: true),
              tags: article.tags,
              canonical_url: article.canonical_url,
              slug: article.stable_slug,
              published: true
            }
          }

          payload[:article][:organization_id] = @organization_id if @organization_id

          response = client.post('articles.json', JSON.generate(payload))

          raise "Dev.to publish error: #{response.status} - #{response.body}" unless response.success?

          puts "  Published to Dev.to: #{JSON.parse(response.body)['url']}"
        end
      end

      def with_client(*args, **kwargs, &block)
        Faraday.new(*args, **kwargs) do |builder|
          builder.headers['api-key'] = @api_key
          builder.headers['Content-Type'] = 'application/json'
          builder.adapter Faraday.default_adapter
        end.then(&block)
      end
    end
  end
end
