# frozen_string_literal: true

require 'active_support/core_ext/hash'
require 'redcarpet'
require 'russian'

module Skriptorium
  # A single article with normalized metadata (title, tags, slug, UTC timestamps)
  # and content convertible between Markdown and HTML representations.
  class Article
    attr_reader :id, :title, :content, :tags, :canonical_url, :published_at, :slug
    attr_accessor :cover_image

    FRONT_MATTER_RX = /---([\s\S]*?)---/
    FRONT_MATTER_LINE_RX = /^(?<key>\w+)\s*:\s*(?<value>.*)/

    def initialize(attrs)
      @id = attrs[:id]
      @title = attrs.fetch(:title).to_s.strip
      @tags = [attrs[:tags]].flatten.compact.uniq.sort
      @canonical_url = attrs[:canonical_url]&.strip
      @published_at = self.class.to_utc(attrs[:published_at] || DateTime.now)
      @cover_image = attrs[:cover_image]

      @slug = attrs[:slug]&.strip || stable_slug

      @markdown = attrs[:markdown]
      @html = attrs[:html]
      raw = attrs[:content].to_s.strip
      @content = if markdown?
                   @front_matter = parse_front_matter(raw) || {}.with_indifferent_access
                   raw.gsub(/---([\s\S]*?)---/, '').strip
                 else
                   @front_matter = {}.with_indifferent_access
                   raw
                 end
    end

    def same?(other)
      (@slug && @slug == other.slug) ||
        (@title && @title == other.title) ||
        (@canonical_url && @canonical_url == other.canonical_url)
    end

    def front_matter(key = nil)
      key ? @front_matter&.fetch(key, nil) : @front_matter
    end

    def stable_slug
      sl = Russian.transliterate(@title)
      # !! НЕ ТРОГАТЬ ЭТОТ regexp !!
      sl.downcase.strip.gsub(/[\W\-_]+/, '_').gsub(/_$/, '').gsub(/^_/, '')
    end

    def markdown?
      @markdown
    end

    def html?
      @html
    end

    def to_html
      html? ? @content : markdown_to_html(@content)
    end

    def to_markdown(front_matter_extra = {})
      c = if markdown?
            @content
          else
            html_to_markdown(@content)
          end.strip

      header = front_matter.merge(
        {
          title: title,
          tags: [tags].flatten.compact,
          canonical_url: canonical_url,
          slug: stable_slug,
          cover_image: cover_image,
          image: cover_image,
          published_at: published_at&.strftime('%Y-%m-%d %H:%M:%S %z'),
          date: published_at&.strftime('%Y-%m-%d %H:%M:%S %z')
        }.compact.with_indifferent_access
      ).merge(front_matter_extra.with_indifferent_access)

      [
        header.to_hash.sort.to_h.to_yaml.strip,
        '---',
        c
      ].join("\n")
    end

    def markdown_to_html(data)
      renderer = Redcarpet::Render::HTML.new(prettify: true)
      md = Redcarpet::Markdown.new(renderer, fenced_code_blocks: true)
      md.render(data)
    end

    def html_to_markdown(data)
      ReverseMarkdown.convert(data)
    end

    def parse_front_matter(data)
      if (md_fm = data.match(FRONT_MATTER_RX))
        front_matter = md_fm[1].strip.split("\n").map do |line|
          md = line.match(FRONT_MATTER_LINE_RX)
          "#{md[:key]}: '#{md[:value]}'"
        end.join("\n")
        YAML.safe_load(front_matter).with_indifferent_access
      end
    end

    # Accepts date strings (RFC-822, ISO-8601, ...) and Date/Time/DateTime objects.
    # @return [DateTime, nil] normalized to UTC
    def self.parse_date(value)
      to_utc(
        case value
        when nil then nil
        when DateTime then value
        when Time then value.to_datetime
        else DateTime.parse(value.to_s)
        end
      )
    rescue StandardError
      nil
    end

    # @return [DateTime, Time, nil] normalized to UTC
    def self.to_utc(time)
      return nil if time.nil?

      time = time.to_datetime if time.is_a?(Date) && !time.is_a?(DateTime)
      time.is_a?(DateTime) ? time.new_offset(0) : time.getutc
    end
  end
end
