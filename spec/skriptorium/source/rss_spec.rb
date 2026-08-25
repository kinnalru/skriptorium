# frozen_string_literal: true

RSpec.describe Skriptorium::RSS::Source do
  let(:fixture_path) { 'test/fixtures/rss_teletype.xml' }
  let(:rss_xml) { File.read(fixture_path) }
  let(:source) { described_class.new('url' => 'https://teletype.in/rss/jerry_ru', 'limit' => 2) }

  before do
    stub_request(:get, 'https://teletype.in/rss/jerry_ru')
      .to_return(status: 200, body: rss_xml, headers: { 'Content-Type' => 'application/rss+xml' })
  end

  it 'fetches and parses RSS articles' do
    articles = source.fetch_latest
    expect(articles.length).to eq(2)

    first = articles[0]
    expect(first.title).to eq('Syncerman: от bash-скриптов к Go cli для пяти облаков одновременно')
    expect(first.canonical_url).to include('teletype.in/@jerry_ru/NpCFHTA1uZQ')
    expect(first.content).to be_a(String)
    expect(first.content).not_to be_empty
    expect(first.published_at).to be_a(DateTime)
    expect(first.published_at.strftime('%Y-%m-%d %H:%M:%S %z')).to eq('2026-07-21 15:46:22 +0000')
    expect(first.slug).to include('syncerman')
    expect(first.slug).to include('bash')
    expect(first.slug).to include('go_cli')
    expect(first.slug).not_to be_empty
  end

  it 'keeps HTML content as is' do
    articles = source.fetch_latest
    first = articles[0]
    expect(first.content).to include('<figure') # HTML preserved
    expect(first.content).to include('Syncerman') # text preserved
  end
end
