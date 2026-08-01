require 'active_support/core_ext/hash'
require 'active_support/notifications'
require 'active_support/cache'
require 'active_support/cache/memory_store'

module Skriptorium
  class BaseDestination
    attr_reader :config, :cache

    def initialize(config)
      @config = config
      @cache = ActiveSupport::Cache::MemoryStore.new
    end

    def with_cache(*args, **kwargs, &block)
      @cache.fetch([self.class.to_s, *args], **kwargs, &block)
    end

    def exists?(article)
      raise NotImplementedError, "#{self.class} must implement #exists?"
    end

    def publish(article)
      raise NotImplementedError, "#{self.class} must implement #publish"
    end
  end
end
