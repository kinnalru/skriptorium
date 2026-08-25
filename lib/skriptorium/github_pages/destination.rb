# frozen_string_literal: true

require 'faraday'
require 'base64'

module Skriptorium
  module GitHubPages
    # Commits rendered Markdown posts to a GitHub repository
    # (e.g. a GitHub Pages Jekyll _posts directory) via the Contents API.
    class Destination < BaseDestination
      def initialize(config)
        super
        @repo = config['repo']
        @token = config['token']
        @branch = config['branch'] || 'master'
        @path = config['path'] || '_posts'
      end

      def exists?(article)
        filename = generate_filename(article)

        with_client(url: "https://api.github.com/repos/#{@repo}/contents/#{@path}/#{filename}") do |client|
          client.get('').success?
        end
      end

      def publish(article)
        filename = generate_filename(article)
        content = article.to_markdown(layout: 'post', date: article.published_at.strftime('%Y-%m-%d %H:%M:%S %z'))

        with_client(url: "https://api.github.com/repos/#{@repo}/contents/#{@path}/#{filename}") do |client|
          payload = {
            message: "Add post: #{article.title}",
            content: Base64.strict_encode64(content),
            branch: @branch
          }

          response = client.put('', JSON.generate(payload))

          # Если файл уже существует — GitHub требует sha для обновления
          if !response.success? && response.status == 422
            get_resp = client.get('')
            if get_resp.success?
              sha = JSON.parse(get_resp.body)['sha']
              payload[:sha] = sha
              payload[:message] = "Update post: #{article.title}"
              response = client.put('', JSON.generate(payload))
            end
          end

          raise "GitHub publish error: #{response.status} - #{response.body}" unless response.success?

          puts "  Published to GitHub Pages: #{JSON.parse(response.body)['html_url']}"
        end
      end

      private

      def generate_filename(article)
        "#{article.published_at.strftime('%Y-%m-%d')}-#{article.stable_slug}.md"
      end

      def with_client(*args, **kwargs, &block)
        Faraday.new(*args, **kwargs) do |builder|
          builder.headers['Authorization'] = "token #{@token}"
          builder.headers['Content-Type'] = 'application/json'
          builder.headers['Accept'] = 'application/vnd.github.v3+json'
          builder.adapter Faraday.default_adapter
        end.then(&block)
      end
    end
  end
end
