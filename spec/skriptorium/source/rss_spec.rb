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

  describe 'tags from <category> and <tt:hashtag>' do
    let(:rss_xml) do
      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:tt="http://teletype.media/rss">
          <channel>
            <title>Tags Feed</title>
            <link>https://teletype.in/@jerry_ru</link>
            <description>tags test feed</description>
            <item>
              <title>First</title>
              <link>https://teletype.in/@jerry_ru/first</link>
              <description>first article</description>
              <pubDate>Tue, 21 Jul 2026 15:46:22 +0000</pubDate>
              <guid isPermaLink="true">https://teletype.in/@jerry_ru/first</guid>
              <category>блог</category>
              <tt:hashtag>санкции</tt:hashtag>
              <tt:hashtag>it</tt:hashtag>
            </item>
            <item>
              <title>Second</title>
              <link>https://teletype.in/@jerry_ru/second</link>
              <description>second article</description>
              <pubDate>Mon, 20 Jul 2026 10:00:00 +0000</pubDate>
              <guid isPermaLink="true">https://teletype.in/@jerry_ru/second</guid>
              <category>дети</category>
              <category>книги</category>
            </item>
          </channel>
        </rss>
      XML
    end

    before do
      stub_request(:get, 'https://teletype.in/rss/jerry_ru')
        .to_return(status: 200, body: rss_xml, headers: { 'Content-Type' => 'application/rss+xml' })
    end

    it 'merges category and hashtag tags per item' do
      articles = described_class.new('url' => 'https://teletype.in/rss/jerry_ru').fetch_latest

      expect(articles[0].tags).to eq(%w[it блог санкции])
      expect(articles[1].tags).to eq(%w[дети книги])
    end
  end

  describe 'pagination via atom:link rel="next"' do
    let(:page1) { File.read('test/fixtures/rss_paged_1.xml') }
    let(:page2) { File.read('test/fixtures/rss_paged_2.xml') }

    before do
      stub_request(:get, 'https://teletype.in/rss/jerry_ru')
        .to_return(status: 200, body: page1, headers: { 'Content-Type' => 'application/rss+xml' })
      stub_request(:get, 'https://teletype.in/rss/jerry_ru?offset=10')
        .to_return(status: 200, body: page2, headers: { 'Content-Type' => 'application/rss+xml' })
    end

    it 'fetches articles from all pages' do
      source = described_class.new('url' => 'https://teletype.in/rss/jerry_ru')
      articles = source.fetch_latest

      expect(articles.map(&:title)).to eq(['Page 1 Article', 'Page 2 Article'])
    end

    it 'does not fetch the next page when limit is reached' do
      source = described_class.new('url' => 'https://teletype.in/rss/jerry_ru', 'limit' => 1)
      articles = source.fetch_latest

      expect(articles.length).to eq(1)
      expect(articles[0].title).to eq('Page 1 Article')
      expect(a_request(:get, 'https://teletype.in/rss/jerry_ru?offset=10')).not_to have_been_made
    end

    it 'resolves relative next links against the current page url' do
      body = page1.sub('href="https://teletype.in/rss/jerry_ru?offset=10"', 'href="?offset=10"')
      stub_request(:get, 'https://teletype.in/rss/jerry_ru')
        .to_return(status: 200, body: body, headers: { 'Content-Type' => 'application/rss+xml' })

      source = described_class.new('url' => 'https://teletype.in/rss/jerry_ru')
      articles = source.fetch_latest

      expect(articles.map(&:title)).to eq(['Page 1 Article', 'Page 2 Article'])
    end

    it 'stops when a next link points to an already visited page' do
      loop1 = File.read('test/fixtures/rss_loop_1.xml')
      loop2 = File.read('test/fixtures/rss_loop_2.xml')

      stub_request(:get, 'https://teletype.in/rss/jerry_ru')
        .to_return(status: 200, body: loop1, headers: { 'Content-Type' => 'application/rss+xml' })
      stub_request(:get, 'https://teletype.in/rss/jerry_ru?offset=10')
        .to_return(status: 200, body: loop2, headers: { 'Content-Type' => 'application/rss+xml' })

      source = described_class.new('url' => 'https://teletype.in/rss/jerry_ru')
      articles = source.fetch_latest

      expect(articles.map(&:title)).to eq(['Loop Page 1 Article', 'Loop Page 2 Article'])
    end

    it 'limits the number of fetched pages via max_pages' do
      stub_request(:get, 'https://teletype.in/rss/jerry_ru?offset=10')
        .to_return(status: 200, body: page1.gsub('Page 1 Article', 'Page 2 Article')
                                          .gsub('https://teletype.in/@jerry_ru/page1', 'https://teletype.in/@jerry_ru/page2')
                                          .sub('href="https://teletype.in/rss/jerry_ru?offset=10"', 'href="https://teletype.in/rss/jerry_ru?offset=20"'),
                   headers: { 'Content-Type' => 'application/rss+xml' })

      source = described_class.new('url' => 'https://teletype.in/rss/jerry_ru', 'max_pages' => 2)
      articles = source.fetch_latest

      expect(articles.length).to eq(2)
      expect(a_request(:get, 'https://teletype.in/rss/jerry_ru?offset=20')).not_to have_been_made
    end
  end
end
