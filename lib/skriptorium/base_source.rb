require 'fastimage'

module Skriptorium
  class BaseSource
    IMAGE_EXTENSIONS = %w[.png .jpg .jpeg].freeze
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

    def fetch_latest
      stream = fetch
      filtered = apply_filter(stream)
      enriched = filtered.map { |article| enrich_article(article) }
      enriched.first(@limit)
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
      return nil if content.nil? || content.to_s.strip.empty?

      # 1. HTML img tags first — they may have width/height attributes
      content.scan(/<img[^>]*>/i).each do |img_tag|
        src = extract_src(img_tag)
        next unless src && image_url?(src)
        return src if image_large_enough?(src, html_tag: img_tag)
      end

      # 2. Markdown images
      content.scan(/!\[.*?\]\((.+?)\)/).each do |match|
        url = match[0].split(' ').first
        next unless image_url?(url)
        return url if image_large_enough?(url)
      end

      nil
    end

    private

    def image_url?(url)
      return false if url.nil? || url.empty?
      ext = File.extname(url.split('?').first.split('#').first).downcase
      IMAGE_EXTENSIONS.include?(ext)
    end

    def extract_src(img_tag)
      img_tag.match(/src=["']([^"']+)["']/i)&.[](1)
    end

    def image_large_enough?(url, html_tag: nil)
      if html_tag
        width = extract_html_width(html_tag)
        return true if width && width > MIN_IMAGE_WIDTH
      end

      check_remote_width(url)
    rescue StandardError
      false
    end

    def extract_html_width(html_tag)
      if html_tag =~ /width=["']?(\d+)["']?/i
        $1.to_i
      elsif html_tag =~ /style=["'][^"']*width:\s*(\d+)px/i
        $1.to_i
      else
        nil
      end
    end

    def check_remote_width(url)
      size = FastImage.size(url)
      return false unless size && size.is_a?(Array) && size.length >= 2
      size[0] > MIN_IMAGE_WIDTH
    rescue WebMock::NetConnectNotAllowedError, StandardError
      false
    end
  end
end
