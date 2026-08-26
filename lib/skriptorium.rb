# frozen_string_literal: true

require 'yaml'
require 'date'
require 'faraday'
require 'reverse_markdown'
require 'json'
require 'base64'
require 'rss'

require_relative 'skriptorium/version'
require_relative 'skriptorium/config'
require_relative 'skriptorium/article'
require_relative 'skriptorium/image_urls'
require_relative 'skriptorium/base_source'
require_relative 'skriptorium/base_destination'
require_relative 'skriptorium/dev_to/source'
require_relative 'skriptorium/dev_to/destination'
require_relative 'skriptorium/rss/source'
require_relative 'skriptorium/teletype/source'
require_relative 'skriptorium/github_pages/destination'
require_relative 'skriptorium/blogger/destination'
require_relative 'skriptorium/local/destination'
require_relative 'skriptorium/hashnode/destination'

# Main entry point: loads configuration, fetches articles from the source
# and publishes them to every configured destination.
module Skriptorium
  # Base error class for all Skriptorium-specific errors.
  class Error < StandardError; end

  def self.run(config_path, dry_run: false, verbose: false)
    config = Config.load(config_path)

    source = build_source(config.source)
    destinations = config.destinations.map { |d| build_destination(d) }.compact

    articles = source.fetch_latest

    if verbose
      puts "Found #{articles.length} article(s) from source:"
      articles.each do |article|
        puts "  => #{article.title}"
      end
    end

    destinations.each do |destination|
      puts "[SCAN] #{destination.class.name}"

      to_publish = articles.take_while do |a|
        if destination.exists?(a)
          puts "  [SKIP] Article '#{a.title}' already exists in #{destination.class.name}"
          false
        else
          puts "  [TAKE] Article '#{a.title}'"
          true
        end
      end

      to_publish.sort_by(&:published_at).each_with_index do |article, index|
        puts "  [PUBLISH] Publishing '#{article.title}' to #{destination.class.name}"
        if dry_run
          puts '    (dry-run mode, not actually publishing)'
        elsif config.source['sort']
          destination.publish(article, index: index)
        else
          destination.publish(article)
        end
      end
    end
  end

  def self.build_source(source_config)
    case source_config['type']
    when 'dev_to' then DevTo::Source.new(source_config)
    when 'rss' then RSS::Source.new(source_config)
    when 'teletype' then Teletype::Source.new(source_config)
    else raise Error, "Unknown source type: #{source_config['type']}"
    end
  end

  def self.build_destination(dest_config)
    case dest_config['type']
    when 'dev_to' then DevTo::Destination.new(dest_config)
    when 'hashnode' then Hashnode::Destination.new(dest_config)
    when 'github_pages' then GitHubPages::Destination.new(dest_config)
    when 'blogger' then Blogger::Destination.new(dest_config)
    when 'local' then Local::Destination.new(dest_config)
      # else raise Error, "Unknown destination type: #{dest_config['type']}"
    end
  end
end
