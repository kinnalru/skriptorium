module Skriptorium
  module Teletype
    # Parses server-rendered Teletype article pages
    # (https://teletype.media/@user/<article_uri>).
    module Html
      # Matches <meta> tags regardless of attribute order:
      #   <meta property="X" content="Y"> or <meta content="Y" property="X">
      def self.meta_rx(property)
        %r{<meta[^>]*property="#{property}"[^>]*content="([^"]*)"[^>]*?>|<meta[^>]*content="([^"]*)"[^>]*property="#{property}"[^>]*?>}
      end

      TITLE_RX = /<h1 class="article__header_title"[^>]*>(.*?)<\/h1>/m.freeze
      OG_TITLE_RX = /property="og:title" content="([^"]*)"/.freeze
      CONTENT_RX = /<article class="article__content[^"]*"[^>]*>(.*?)<\/article>/m.freeze
      CANONICAL_RX = /<link rel="canonical" href="([^"]*)"/.freeze

      NOSCRIPT_IMG_RX = /<noscript>\s*<img([^>]*)>\s*<\/noscript>/i.freeze
      SVG_RX = /<svg.*?<\/svg>/im.freeze
      COMMENT_RX = /<!--.*?-->/m.freeze
      ANCHOR_RX = /<a name="[^"]*"><\/a>/i.freeze
      IFRAME_RX = /<iframe([^>]*)>(?:.*?)<\/iframe>/im.freeze
      PRE_RX = /<pre([^>]*)>(.*?)<\/pre>/im.freeze
      PRE_BLOCK_RX = %r{(<pre>.*?</pre>)}im.freeze
      DATA_ATTR_RX = /\s(?:data-[a-z0-9-]+|itemprop|itemscope|itemtype|data-v-[a-z0-9]+)(?:="[^"]*")?/i.freeze
      LOADER_RX = /<div class="loader"><div class="preloader[^"]*"[^>]*><\/div><\/div>/i.freeze
      YOUTUBE_EMBED_RX = %r{https?://(?:www\.)?youtube(?:-nocookie)?\.com/embed/([^?&"']+)}.freeze
      SECTION_RX = meta_rx('article:section').freeze
      PUBLISHED_TIME_RX = meta_rx('article:published_time').freeze
      MODIFIED_TIME_RX = meta_rx('article:modified_time').freeze

      module_function

      # @return [String, nil]
      def title(html)
        tag = html[TITLE_RX, 1]
        return strip_tags(tag).strip unless tag.nil? || tag.strip.empty?

        og = html[OG_TITLE_RX, 1]
        og&.strip
      end

      # Cleaned article body HTML (Vue hydration noise removed).
      # @return [String] empty string when article body is missing
      def content(html)
        fragment = html[CONTENT_RX, 1]
        return '' if fragment.nil?

        clean(fragment)
      end

      # @return [String, nil] raw ISO timestamp: article:published_time,
      #   falling back to article:modified_time
      def published_at(html)
        meta_content(html, PUBLISHED_TIME_RX) || meta_content(html, MODIFIED_TIME_RX)
      end

      # Article section (topic) from the article:section meta tag.
      # @return [Array<String>]
      def section(html)
        value = meta_content(html, SECTION_RX)
        return [] if value.nil? || value.strip.empty?

        [value.strip]
      end

      # @return [String, nil] canonical link href
      def canonical_url(html)
        html[CANONICAL_RX, 1]
      end

      def clean(fragment)
        out = replace_blocks(fragment)
        out = strip_noise(out)
        collapse_whitespace(out)
      end

      # Removes hydration noise outside <pre> blocks, keeping
      # code samples with data-* / itemprop text intact.
      def strip_noise(html)
        html.split(PRE_BLOCK_RX).map do |chunk|
          chunk.start_with?('<pre>') ? chunk : remove_noise(chunk)
        end.join
      end

      def remove_noise(fragment)
        fragment.gsub(SVG_RX, '')
                .gsub(COMMENT_RX, '')
                .gsub(ANCHOR_RX, '')
                .gsub(LOADER_RX, '')
                .gsub(DATA_ATTR_RX, '')
      end

      # Collapses whitespace outside <pre> blocks, keeping code line breaks intact.
      def collapse_whitespace(html)
        html.split(PRE_BLOCK_RX).map do |chunk|
          chunk.start_with?('<pre>') ? chunk : chunk.gsub(/\s+/, ' ')
        end.join.strip
      end

      def replace_blocks(fragment)
        out = fragment.gsub(NOSCRIPT_IMG_RX) { "<img#{Regexp.last_match(1)}>" }
        out = out.gsub(PRE_RX) { pre_replacement(Regexp.last_match(1), Regexp.last_match(2)) }
        out.gsub(IFRAME_RX) { iframe_replacement(Regexp.last_match(1)) }
      end

      def pre_replacement(attrs, code)
        lang = attrs[/\sdata-lang="([^"]*)"/i, 1].to_s.strip
        cls = lang.empty? ? '' : " class=\"language-#{lang}\""
        "<pre><code#{cls}>#{code.strip}</code></pre>"
      end

      def iframe_replacement(attrs)
        src = attrs[/\ssrc="([^"]*)"/i, 1].to_s.strip
        return '' if src.empty? || src.start_with?('data:')

        url = youtube_watch_url(src) || src
        "<p><a href=\"#{url}\">#{url}</a></p>"
      end

      def youtube_watch_url(src)
        id = src[YOUTUBE_EMBED_RX, 1]
        "https://www.youtube.com/watch?v=#{id}" if id
      end

      def strip_tags(tag)
        tag.gsub(/<[^>]+>/, '')
      end

      # @return [String, nil] content attribute value for a meta tag
      def meta_content(html, rx)
        html =~ rx ? (Regexp.last_match(1) || Regexp.last_match(2)) : nil
      end
    end
  end
end
