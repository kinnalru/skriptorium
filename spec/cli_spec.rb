# frozen_string_literal: true

require 'English'
RSpec.describe 'SkriptoriumCLI' do
  it 'shows help' do
    output = `bundle exec ruby bin/skriptorium help`
    expect(output).to include('sync')
    expect(output).to include('validate')
    expect(output).to include('version')
    expect(output).to include('--config')
    expect(output).to include('--dry-run')
  end

  it 'shows version' do
    output = `bundle exec ruby bin/skriptorium version`
    expect(output).to include('Skriptorium ')
  end

  it 'validates a correct config' do
    File.write('/tmp/valid_config.yml', <<~YAML)
      source:
        type: rss
        url: http://example.com/rss
      destinations: []
    YAML

    output = `bundle exec ruby bin/skriptorium validate --config /tmp/valid_config.yml 2>&1`
    expect(output).to include('Configuration is valid')
  ensure
    FileUtils.rm_f('/tmp/valid_config.yml')
  end

  it 'fails validate with missing config' do
    output = `bundle exec ruby bin/skriptorium validate --config /tmp/nonexistent.yml 2>&1`
    expect(output).to include('Config file not found')
    expect($CHILD_STATUS.exitstatus).not_to eq(0)
  end

  it 'rejects unknown command' do
    output = `bundle exec ruby bin/skriptorium foobar 2>&1`
    expect(output).to include('Unknown command')
    expect($CHILD_STATUS.exitstatus).to eq(1)
  end
end
