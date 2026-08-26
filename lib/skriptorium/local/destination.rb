# frozen_string_literal: true

require 'fileutils'
require 'faraday'
require 'faraday/follow_redirects'
require_relative '../image_urls'

module Skriptorium
  module Local
    # Writes articles (HTML or Markdown) to a local directory,
    # downloading and deduplicating referenced images.
    class Destination < BaseDestination
      USER_AGENT = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) ' \
                   'Chrome/150.0.0.0 Safari/537.36'

      CONTENT_TYPE_EXTENSIONS = {
        'image/jpeg' => '.jpg',
        'image/jpg' => '.jpg',
        'image/pjpeg' => '.jpg',
        'image/png' => '.png',
        'image/gif' => '.gif',
        'image/webp' => '.webp',
        'image/svg+xml' => '.svg',
        'image/bmp' => '.bmp',
        'image/avif' => '.avif'
      }.freeze

      MARKDOWN_IMAGE_RX = /(!\[[^\]]*\]\()(\S+?)(\s+"[^"]*")?(\))/
      MARKDOWN_LINK_RX = /(\[[^\]]*\]\()(\S+?)(\s+"[^"]*")?(\))/
      HTML_IMG_SRC_RX = /(<img[^>]*?\ssrc=["'])([^"']+)(["'])/i
      HTML_IMG_SRCSET_RX = /(<img[^>]*?\ssrcset=["'])([^"']+)(["'])/i
      HTML_A_HREF_RX = /(<a[^>]*?\shref=["'])([^"']+)(["'])/i
      FRONT_MATTER_IMAGE_RX = /^((?:cover_image|image):\s*)(\S+)(\s*)$/

      def initialize(config)
        super
        @path = config['path']
        @format = config.fetch('format', 'html')
        @rewrite_image_links = config.fetch('rewrite_image_links', false)
      end

      def exists?(article)
        File.exist?(filepath(article))
      end

      def publish(article, index: nil)
        FileUtils.mkdir_p(@path)

        downloads = download_images(article, index: index)
        content = @format == 'html' ? article.to_html : article.to_markdown
        content = rewrite_image_links(content, downloads) if @rewrite_image_links

        path = filepath(article, index: index)
        File.write(path, content)
        puts "  Saved to Local: #{path}"
      end

      private

      def filepath(article, index: nil)
        if index
          File.join(@path, "#{index}_#{article.stable_slug}.#{@format}")
        else
          File.join(@path, "#{article.stable_slug}.#{@format}")
        end
      end

      def images_dir(article, index: nil)
        if index
          File.join(@path, "#{index}_#{article.stable_slug}")
        else
          File.join(@path, article.stable_slug)
        end
      end

      # Downloads all images of the article.
      # @return [Hash<String, String>] full resolution image URL => path
      #   relative to the saved article file
      def download_images(article, index: nil)
        cover_url = ImageUrls.full_resolution_url(article.cover_image.to_s.strip)
        urls = ImageUrls.all_image_urls(article.content, image_extensions: nil)
        urls.unshift(cover_url) unless cover_url.empty?
        urls.uniq!
        return {} if urls.empty?

        dir = images_dir(article, index: index)
        FileUtils.mkdir_p(dir)
        used_names = Hash.new(0)

        urls.each_with_object({}) do |url, downloads|
          filename = download_image(url, dir, used_names, base_name: url == cover_url ? 'cover' : nil)
          if filename.nil?
            fallback_url = url.to_s.sub('teletype.in', 'teletype.media')
            if fallback_url != url
              filename = download_image(fallback_url, dir, used_names,
                                        base_name: fallback_url == cover_url ? 'cover' : nil)
            end
          end
          next if filename.nil?

          downloads[url] = File.join(File.basename(dir), filename)
        end
      end

      def download_image(url, dir, used_names, base_name: nil)
        response = fetch_image(url)
        content_type = image_content_type(url, response)
        return nil if content_type.nil?

        effective_url = response.env[:url] || url
        filename = image_filename(effective_url, response.headers['Content-Disposition'],
                                  content_type, used_names, base_name)
        save_image(response.body, File.join(dir, filename))
        filename
      rescue StandardError => e
        warn "  [WARN] Local: failed to download #{url}: #{e.class} #{e.message}"
        nil
      end

      def fetch_image(url)
        image_connection.get(url)
      end

      def image_connection
        @image_connection ||= Faraday.new do |conn|
          conn.headers['User-Agent'] = USER_AGENT
          conn.response :follow_redirects, limit: 5
        end
      end

      def image_content_type(url, response)
        unless response&.success?
          warn "  [WARN] Local: failed to download #{url}: HTTP #{response&.status}"
          return nil
        end

        content_type = response.headers['Content-Type'].to_s.split(';').first.strip.downcase
        unless content_type.start_with?('image/')
          warn "  [WARN] Local: #{url} is not an image (#{content_type}), skipped"
          return nil
        end

        content_type
      end

      def save_image(body, target)
        if File.exist?(target)
          puts "  Image already exists: #{target}"
        else
          File.binwrite(target, body)
          puts "  Saved image: #{target}"
        end
        target
      end

      def image_filename(url, content_disposition, content_type, used_names, base_name)
        name = base_name ||
               filename_from_content_disposition(content_disposition) ||
               filename_from_url(url) ||
               'image'
        stem, ext = split_filename(sanitize_filename(name), content_type)
        unique_filename("#{stem}#{ext}", used_names)
      end

      def split_filename(name, content_type)
        ext = File.extname(name)
        return [name[0...-ext.length], ext] unless ext.empty?

        [name, CONTENT_TYPE_EXTENSIONS.fetch(content_type, '')]
      end

      def unique_filename(filename, used_names)
        suffix = used_names[filename]
        if suffix.positive?
          ext = File.extname(filename)
          stem = ext.empty? ? filename : filename[0...-ext.length]
          filename = "#{stem}-#{suffix}#{ext}"
        end
        used_names[filename] += 1
        filename
      end

      def filename_from_content_disposition(header)
        header = header.to_s
        return nil if header.strip.empty?

        utf8_name = header[/filename\*\s*=\s*(?:utf-8|utf8)?''([^;]+)/i, 1]
        plain_name = header[/filename\s*=\s*"?([^";]+)"?/i, 1]

        name = header_filename(utf8_name && ImageUrls.percent_decode(utf8_name))
        name || header_filename(plain_name)
      end

      def header_filename(name)
        return nil if name.nil?

        name = sanitize_filename(name.strip)
        name == 'image' ? nil : name
      end

      def filename_from_url(url)
        path = url.to_s.split('?').first.to_s.split('#').first
        header_filename(File.basename(ImageUrls.percent_decode(path)))
      end

      def sanitize_filename(name)
        name = File.basename(name.to_s)
        name = name.gsub(%r{[\x00-\x1f/\\]}, '_').strip
        name.empty? || name == '.' || name == '..' ? 'image' : name
      end

      # Replaces remote image URLs with paths of downloaded copies.
      # Handles markdown and html images (including images wrapped in links),
      # srcset entries and cover_image/image front matter values.
      def rewrite_image_links(text, downloads)
        return text if downloads.empty?

        text.gsub(MARKDOWN_IMAGE_RX) { rewrite_url_match(Regexp.last_match, downloads) }
            .gsub(HTML_IMG_SRC_RX) { rewrite_url_match(Regexp.last_match, downloads) }
            .gsub(HTML_IMG_SRCSET_RX) { rewrite_srcset_match(Regexp.last_match, downloads) }
            .gsub(MARKDOWN_LINK_RX) { rewrite_url_match(Regexp.last_match, downloads) }
            .gsub(HTML_A_HREF_RX) { rewrite_url_match(Regexp.last_match, downloads) }
            .gsub(FRONT_MATTER_IMAGE_RX) { rewrite_url_match(Regexp.last_match, downloads) }
      end

      def rewrite_url_match(match, downloads)
        path = local_image_path(match[2], downloads)
        return match[0] unless path

        match.captures.tap { |parts| parts[1] = path }.join
      end

      def rewrite_srcset_match(match, downloads)
        entries = match[2].split(',').map do |entry|
          url, descriptor = entry.strip.split(/\s+/, 2)
          path = local_image_path(url, downloads)
          path ? [path, descriptor].compact.join(' ') : entry.strip
        end
        "#{match[1]}#{entries.join(', ')}#{match[3]}"
      end

      def local_image_path(url, downloads)
        key = ImageUrls.full_resolution_url(url.to_s)
        downloads[key] || downloads[url]
      end
    end
  end
end
