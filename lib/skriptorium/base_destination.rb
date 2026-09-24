# frozen_string_literal: true

require 'active_support/core_ext/hash'
require 'active_support/notifications'
require 'active_support/cache'
require 'active_support/cache/memory_store'

module Skriptorium
  # Abstract base class for publishing destinations.
  # Subclasses must implement #exists? and #publish.
  class BaseDestination
    attr_reader :config, :cache

    def initialize(config)
      @config = config
      @cache = ActiveSupport::Cache::MemoryStore.new
    end

    # rubocop:disable-next Style/ArgumentsForwarding
    def with_cache(*args, **kwargs, &block)
      @cache.fetch([self.class.to_s, *args], **kwargs, &block)
    end

    def exists?(article)
      raise NotImplementedError, "#{self.class} must implement #exists?"
    end

    def publish(article)
      raise NotImplementedError, "#{self.class} must implement #publish"
    end

    # Timestamped name prefix shared by files and asset directories,
    # e.g. "2026-07-21-my-article".
    def file_stem(article)
      "#{article.published_at.strftime('%Y-%m-%d')}-#{article.stable_slug}"
    end

    def generate_filename(article)
      "#{file_stem(article)}.md"
    end
  end
end
