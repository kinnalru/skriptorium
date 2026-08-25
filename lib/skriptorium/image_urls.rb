module Skriptorium
  # Extracts image URLs from HTML / Markdown content
  # and resolves CDN thumbnails to full resolution originals.
  module ImageUrls
    IMAGE_EXTENSIONS = %w[.png .jpg .jpeg].freeze

    IMG_TAG_RX = /<img[^>]*>/i.freeze
    SRC_RX = /\ssrc=["']([^"']+)["']/i.freeze
    SRCSET_RX = /\ssrcset=["']([^"']+)["']/i.freeze
    WIDTH_RX = /\swidth=["'](\d+)["']/i.freeze
    MARKDOWN_IMAGE_RX = /!\[.*?\]\((.+?)\)/.freeze
    EMBEDDED_URL_RX = /\Ahttps?%3A%2F%2F/i.freeze

    module_function

    # @param content [String] HTML or Markdown content
    # @param image_extensions [Array<String>, nil] allowed extensions filter,
    #   pass nil to skip filtering
    # @return [Array<String>] unique image URLs in order of appearance
    def all_image_urls(content, image_extensions: IMAGE_EXTENSIONS)
      image_candidates(content, image_extensions: image_extensions).map(&:first).uniq
    end

    # @param content [String] HTML or Markdown content
    # @param image_extensions [Array<String>, nil] allowed extensions filter,
    #   pass nil to skip filtering
    # @return [Array<Array(String, String, nil)>] unique image URLs in order
    #   of appearance, each paired with the width attribute of its HTML
    #   <img> tag (nil when absent, e.g. for markdown images)
    def image_candidates(content, image_extensions: IMAGE_EXTENSIONS)
      return [] if content.nil? || content.to_s.strip.empty?

      raw = html_image_candidates(content.to_s) + markdown_image_candidates(content.to_s)
      pairs = raw.map { |(url, width)| [full_resolution_url(url), width] }
      pairs = pairs.select { |(url, _)| image_url?(url, image_extensions) } if image_extensions
      pairs.uniq
    end

    # Unwraps CDN thumbnails that embed the original URL percent-encoded,
    # e.g. https://media2.dev.to/dynamic/image/width=1000,.../https%3A%2F%2Foriginal.png
    # @return [String] full resolution URL or the original one
    def full_resolution_url(url)
      return url if url.nil? || url.to_s.empty?

      unwrap_embedded_url(url.to_s) || url
    end

    def image_url?(url, image_extensions = IMAGE_EXTENSIONS)
      return false if url.nil? || url.empty?

      ext = File.extname(url.split('?').first.split('#').first).downcase
      image_extensions.include?(ext)
    end

    # Picks the largest variant from a srcset attribute value.
    # @param srcset [String] e.g. "a.png 300w, b.png 800w"
    # @return [String, nil]
    def largest_srcset_url(srcset)
      entries = srcset.to_s.split(',').map(&:strip).reject(&:empty?)
      return nil if entries.empty?

      entries.map { |entry| entry.split(/\s+/, 2) }
             .max_by { |(_, descriptor)| srcset_descriptor_value(descriptor) }
             .first
    end

    # Decodes %XX sequences, leaves all other characters (including `+`) intact.
    def percent_decode(str)
      str.to_s.gsub(/%([0-9A-Fa-f]{2})/) { [Regexp.last_match(1)].pack('H2') }
    end

    def html_image_candidates(content)
      content.scan(IMG_TAG_RX).flat_map do |img_tag|
        width = img_tag[WIDTH_RX, 1]
        tag_image_urls(img_tag).map { |url| [url, width] }
      end
    end

    def markdown_image_candidates(content)
      markdown_image_urls(content).map { |url| [url, nil] }
    end

    def tag_image_urls(img_tag)
      urls = []
      src = img_tag.match(SRC_RX)&.captures&.first
      urls << src if src && !src.empty?
      img_tag.scan(SRCSET_RX).each do |match|
        url = largest_srcset_url(match.first)
        urls << url if url
      end
      urls
    end

    def markdown_image_urls(content)
      content.scan(MARKDOWN_IMAGE_RX)
             .map { |match| match.first.to_s.split(' ').first }
             .reject { |url| url.nil? || url.empty? }
    end

    def unwrap_embedded_url(url)
      path = url.split('?').first.to_s.split('#').first
      last_segment = path.split('/').last.to_s
      return nil unless last_segment =~ EMBEDDED_URL_RX

      decoded = percent_decode(last_segment)
      decoded if decoded =~ %r{\Ahttps?://}i
    end

    def srcset_descriptor_value(descriptor)
      return Float::INFINITY if descriptor.nil? || descriptor.empty?

      if (match = descriptor.match(/(\d+(?:\.\d+)?)w\z/i))
        match[1].to_f
      elsif (match = descriptor.match(/(\d+(?:\.\d+)?)x\z/i))
        match[1].to_f
      else
        0.0
      end
    end
  end
end
