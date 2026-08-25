# frozen_string_literal: true

require 'fastimage'
require_relative 'image_urls'

module Skriptorium
  # Abstract base class for article sources.
  # Subclasses must implement #fetch and #to_article logic;
  # provides filtering, limiting and image enrichment.
  class BaseSource
    MIN_IMAGE_WIDTH = 100

    attr_reader :config, :limit

    def initialize(config)
      @config = config
      @limit = config['limit'] || 10
      @filter = config['filter']
    end

    # @return [Array<Article>]
    def fetch
      raise NotImplementedError, "#{self.class} must implement #fetch"
    end

    # @return [Array<Article>]
    def fetch_latest
      apply_filter(fetch.lazy).first(@limit).map { |article| enrich_article(article) }
    end

    def apply_filter(stream)
      return stream unless @filter

      stream.select do |article|
        pass = @filter.all? do |name, opts|
          case name
          when 'front_matter'
            opts.all? do |k, v|
              article.front_matter(k.strip) == v.to_s.strip
            end
          else
            raise "Invalid filter #{name}: #{opts.inspect}"
          end
        end
        pass
      end
    end

    def enrich_article(article)
      if article.cover_image.nil? || article.cover_image.to_s.strip.empty?
        found = extract_cover_image(article.content)
        article.cover_image = found if found
      end
      article
    end

    def extract_cover_image(content)
      ImageUrls.image_candidates(content).each do |url, width|
        return url if image_large_enough?(url, width)
      end

      nil
    end

    private

    def image_large_enough?(url, width = nil)
      return width.to_i > MIN_IMAGE_WIDTH unless width.nil?

      check_remote_width(url)
    rescue StandardError
      false
    end

    def check_remote_width(url)
      size = FastImage.size(url)
      return false unless size.is_a?(Array) && size.length >= 2

      size[0] > MIN_IMAGE_WIDTH
    rescue WebMock::NetConnectNotAllowedError, StandardError
      false
    end
  end
end
