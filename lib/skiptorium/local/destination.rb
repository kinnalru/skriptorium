require 'fileutils'

module Skiptorium
  module Local
    class Destination < BaseDestination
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
      end

      private

      def filepath(article)
        File.join(@path, "#{article.stable_slug}.#{@format}")
      end
    end
  end
end
