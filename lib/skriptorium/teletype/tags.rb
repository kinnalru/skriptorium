# frozen_string_literal: true

module Skriptorium
  module Teletype
    # Extracts hashtags from the tt-tags block of an article page,
    # in both markup variants:
    #   <div class="tt-tags"><a class="tt-tag" ...>#tag</a>...</div>
    #   <tt-tags><tt-tag name="tag">#tag</tt-tag>...</tt-tags>
    module Tags
      # <div class="tt-tags"><a class="tt-tag" ...>#tag</a>...</div> on article pages
      TAGS_BLOCK_RX = %r{<div[^>]*class="tt-tags"[^>]*>(.*?)</div>}mi
      TAG_ANCHOR_RX = %r{<a[^>]*class="tt-tag"[^>]*>(.*?)</a>}mi
      # <tt-tags><tt-tag name="tag">#tag</tt-tag>...</tt-tags>
      TT_TAGS_BLOCK_RX = %r{<tt-tags[^>]*>(.*?)</tt-tags>}mi
      TT_TAG_NAME_RX = /<tt-tag[^>]*\bname="([^"]*)"/mi
      VUE_COMMENT_RX = /<!--.*?-->/

      module_function

      # @param html [String] full article page html
      # @return [Array<String>] tag names without the leading '#'
      def parse(html)
        out = anchor_tags(html[TAGS_BLOCK_RX, 1].to_s)
        out.concat(named_tags(html[TT_TAGS_BLOCK_RX, 1].to_s))
        out.uniq
      end

      def anchor_tags(block)
        block.scan(TAG_ANCHOR_RX).map do |inner|
          text = inner[0].gsub(VUE_COMMENT_RX, '').gsub(%r{</?[^>]+>}, '').strip
          text.sub(/\A#/, '')
        end.reject(&:empty?)
      end

      def named_tags(block)
        block.scan(TT_TAG_NAME_RX).flatten.map(&:strip).reject(&:empty?)
      end
    end
  end
end
