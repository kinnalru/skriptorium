module Skriptorium
  class Config
    attr_reader :source, :destinations

    def initialize(source, destinations)
      @source = source
      @destinations = destinations
    end

    def self.load(path)
      content = File.read(path)
      content = content.gsub(/\$\{(\w+)\}/) { ENV[$1] || raise("Environment variable #{$1} not set") }
      data = YAML.safe_load(content, permitted_classes: [Date, DateTime, Time, Symbol])

      new(data['source'], data['destinations'])
    end
  end
end
