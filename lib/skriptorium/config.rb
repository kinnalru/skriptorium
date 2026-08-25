# frozen_string_literal: true

module Skriptorium
  # Loads the YAML configuration with ${ENV} variable interpolation.
  class Config
    attr_reader :source, :destinations

    def initialize(source, destinations)
      @source = source
      @destinations = destinations
    end

    def self.load(path)
      content = File.read(path)
      content = content.gsub(/\$\{(\w+)\}/) do
        ENV[::Regexp.last_match(1)] || raise("Environment variable #{::Regexp.last_match(1)} not set")
      end
      data = YAML.safe_load(content, permitted_classes: [Date, DateTime, Time, Symbol])

      new(data['source'], data['destinations'])
    end
  end
end
