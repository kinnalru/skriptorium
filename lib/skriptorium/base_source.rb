module Skriptorium
  class BaseSource
    attr_reader :config, :limit

    def initialize(config)
      @config = config
      @limit = config['limit'] || 10
      @filter = config['filter']
    end

    # @return [Array<Article>]
    def fetch
      raise NotImplementedError, "#{self.class} must implement #fetch_latest"
    end

    def fetch_latest
      filtered = apply_filter(fetch)
      filtered.first(@limit)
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
        # puts "  article \"#{article.title}\" pass=#{pass}"
        pass
      end
    end
  end
end
