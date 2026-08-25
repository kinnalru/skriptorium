# frozen_string_literal: true

RSpec.describe Skriptorium::Config do
  describe '.load' do
    it 'substitutes environment variables' do
      File.write('/tmp/test_config.yml', <<~YAML)
        source:
          type: dev_to
          username: test_user
          limit: 5
        destinations:
          - type: dev_to
            api_key: ${TEST_API_KEY}
      YAML

      ENV['TEST_API_KEY'] = 'secret123'

      config = described_class.load('/tmp/test_config.yml')
      expect(config.source['type']).to eq('dev_to')
      expect(config.source['username']).to eq('test_user')
      expect(config.destinations.first['api_key']).to eq('secret123')
    ensure
      FileUtils.rm_f('/tmp/test_config.yml')
    end

    it 'raises when environment variable is missing' do
      File.write('/tmp/test_config2.yml', <<~YAML)
        source:
          type: rss
          url: http://example.com/rss
        destinations:
          - type: dev_to
            api_key: ${MISSING_VAR}
      YAML

      expect do
        described_class.load('/tmp/test_config2.yml')
      end.to raise_error(RuntimeError, /Environment variable MISSING_VAR not set/)
    ensure
      FileUtils.rm_f('/tmp/test_config2.yml')
    end
  end
end
