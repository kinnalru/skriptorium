# frozen_string_literal: true

require 'fileutils'
require 'faraday'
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

      def initialize(config)
        super
        @path = config['path']
        @format = config.fetch('format', 'html')
      end

      def exists?(article)
        File.exist?(filepath(article))
      end

      def publish(article)
        FileUtils.mkdir_p(@path)

        if @format == 'html'
          File.write(filepath(article), article.to_html)
        else
          File.write(filepath(article), article.to_markdown)
        end
        puts "  Saved to Local: #{filepath(article)}"
        download_images(article)
      end

      private

      def filepath(article)
        File.join(@path, "#{article.stable_slug}.#{@format}")
      end

      def images_dir(article)
        File.join(@path, article.stable_slug)
      end

      def download_images(article)
        cover = ImageUrls.full_resolution_url(article.cover_image.to_s.strip)
        urls = ImageUrls.all_image_urls(article.content, image_extensions: nil)
        urls.unshift(cover) unless cover.empty?
        urls.uniq!
        return if urls.empty?

        dir = images_dir(article)
        FileUtils.mkdir_p(dir)
        used_names = Hash.new(0)

        urls.each do |url|
          next if download_image(url, dir, used_names, base_name: url == cover ? 'cover' : nil)

          url = url.to_s.sub('teletype.in', 'teletype.media')
          download_image(url, dir, used_names, base_name: url == cover ? 'cover' : nil)
        end
      end

      def download_image(url, dir, used_names, base_name: nil)
        response = fetch_image(url)
        content_type = image_content_type(url, response)
        return if content_type.nil?

        filename = image_filename(url, response.headers['Content-Disposition'], content_type, used_names, base_name)
        save_image(response.body, File.join(dir, filename))
        true
      rescue StandardError => e
        warn "  [WARN] Local: failed to download #{url}: #{e.class} #{e.message}"
        false
      end

      def fetch_image(url)
        Faraday.get(url, nil, { 'User-Agent' => USER_AGENT })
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
          return
        end

        File.binwrite(target, body)
        puts "  Saved image: #{target}"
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
    end
  end
end
