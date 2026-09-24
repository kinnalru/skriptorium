# frozen_string_literal: true

RSpec.describe Skriptorium::Teletype::Source do
  def fixtures_dir
    File.expand_path('../../../test/fixtures/teletype', __dir__)
  end

  def example(name)
    File.read(File.join(fixtures_dir, name))
  end

  let(:source) { described_class.new('url' => 'https://teletype.media/@jerry_ru') }

  describe '#initialize' do
    it 'accepts the full blog path' do
      expect(source.instance_variable_get(:@uri)).to eq('jerry_ru')
    end

    it 'strips trailing slash' do
      s = described_class.new('url' => 'https://teletype.media/@jerry_ru/')
      expect(s.instance_variable_get(:@url)).to eq('https://teletype.media/@jerry_ru')
    end

    it 'raises without url' do
      expect { described_class.new({}) }
        .to raise_error(/`url` must be set to the full blog path/)
    end

    it 'raises on url without @handle' do
      expect { described_class.new('url' => 'https://teletype.media/jerry_ru') }
        .to raise_error(/invalid blog url/)
    end
  end

  describe '.to_article' do
    let(:item) do
      {
        'id' => 8_907_723,
        'uri' => 'x7lDs3PQUub',
        'title' => 'API title',
        'published_at' => '2026-08-02T12:22:16.573Z',
        'cut_image' => 'https://img2.teletype.media/cut.jpeg',
        'sharing_image' => 'https://img3.teletype.media/sharing.png',
        'topics' => [{ 'id' => 366, 'uri' => 'blog', 'name' => 'блог' }]
      }
    end

    it 'maps api item and article html to Article' do
      article = described_class.to_article(item, example('8907723.html'), 'jerry_ru')

      expect(article.id).to eq('8907723')
      expect(article.title).to eq('Наконец-то GitHub Pages (и GitLab Pages — для симметрии)')
      expect(article.tags).to eq(['блог'])
      expect(article.canonical_url).to eq('https://teletype.media/@jerry_ru/x7lDs3PQUub')
      expect(article.cover_image).to be_nil
      expect(article.published_at).to eq(DateTime.parse('2026-08-02T12:22:16.580Z'))
      expect(article.html?).to be true
      expect(article.content).to include('Давно присматривался к')
    end

    it 'takes published_at from article:published_time meta over api value' do
      item['published_at'] = '2000-01-01T00:00:00.000Z'
      article = described_class.to_article(item, example('6587988.html'), 'jerry_ru')
      expect(article.published_at).to eq(DateTime.parse('2025-01-20T20:09:22.929Z'))
    end

    it 'takes tags from article:section meta regardless of api item' do
      item['topics'] = [{ 'id' => 67, 'uri' => 'games', 'name' => 'games' }]
      article = described_class.to_article(item, example('6587988.html'), 'jerry_ru')
      expect(article.tags).to eq(['games'])
    end

    it 'adds tags from the tt-tags block on the page' do
      item['topics'] = [{ 'id' => 366, 'uri' => 'blog', 'name' => 'блог' }]
      article = described_class.to_article(item, example('2948925.html'), 'jerry_ru')

      expect(article.tags).to eq(%w[child games дети игрызло семья])
    end

    it 'adds tags from <tt-tags><tt-tag name="..."> markup' do
      html = example('6587988.html').sub('</article>',
                                         '<tt-tags><tt-tag name="жюльверн">#жюльверн</tt-tag>' \
                                         '<tt-tag name="книги">#книги</tt-tag>' \
                                         '<tt-tag name="дети">#дети</tt-tag></tt-tags></article>')
      article = described_class.to_article(item, html, 'jerry_ru')

      expect(article.tags).to eq(%w[games дети жюльверн книги])
    end

    it 'returns empty tags when section meta is missing' do
      article = described_class.to_article(item, example('8866841.html'), 'jerry_ru')
      expect(article.tags).to eq([])
    end

    it 'prefers api title when page has no h1' do
      item['title'] = 'Пост 30.07.2026'
      article = described_class.to_article(item, example('8899369.html'), 'jerry_ru')
      expect(article.title).to eq('Пост 30.07.2026')
    end

    it 'falls back to built url when canonical link is missing' do
      item['uri'] = 'other_uri'
      html = example('8907723.html').gsub('<link rel="canonical" href="https://teletype.media/@jerry_ru/x7lDs3PQUub">',
                                          '')
      article = described_class.to_article(item, html, 'jerry_ru')

      expect(article.canonical_url).to eq('https://teletype.media/@jerry_ru/other_uri')
    end
  end

  describe '#fetch' do
    def api_item(id, uri)
      { 'id' => id, 'uri' => uri, 'title' => "Post #{id}", 'published_at' => '2026-08-01T10:00:00.000Z',
        'cut_image' => nil, 'sharing_image' => nil, 'topics' => [] }
    end

    def stub_api_page(last_article, items)
      body = { 'length' => 33, 'articles' => items }.to_json
      stub_request(:get, "https://teletype.media/api/blogs/uri/jerry_ru/articles?limit=10&last_article=#{last_article}")
        .with(headers: { 'Accept' => 'application/json' })
        .to_return(status: 200, body: body, headers: { 'Content-Type' => 'application/json' })
    end

    def stub_article_page(item, html = nil)
      stub_request(:get, "https://teletype.media/@jerry_ru/#{item['uri']}")
        .to_return(status: 200, body: html || example('8907723.html'))
    end

    it 'paginates until short page' do
      page1 = (3..12).to_a.reverse.map { |i| api_item(i, "uri#{i}") }
      page2 = [api_item(2, 'uri2'), api_item(1, 'uri1')]
      stub_api_page(0, page1)
      stub_api_page(3, page2)
      stub_api_page(1, [])
      page1.each { |i| stub_article_page(i) }
      page2.each { |i| stub_article_page(i) }

      articles = source.fetch.to_a

      expect(articles.length).to eq(12)
      expect(articles.first.id).to eq('12')
      expect(articles.last.id).to eq('1')
    end

    it 'stops on empty page' do
      stub_api_page(0, [])
      expect(source.fetch.to_a).to be_empty
    end

    it 'applies limit before fetching remaining pages' do
      page1 = (12..21).to_a.reverse.map { |i| api_item(i, "uri#{i}") }
      stub_api_page(0, page1)
      stub_api_page(12, [api_item(11, 'uri11')])
      page1.each { |i| stub_article_page(i) }

      articles = source.fetch_latest

      expect(articles.length).to eq(10)
      expect(articles.first.id).to eq('21')
      page2_url = 'https://teletype.media/api/blogs/uri/jerry_ru/articles?limit=10&last_article=12'
      expect(a_request(:get, page2_url)).not_to have_been_made
    end

    it 'skips article when its page fails to load' do
      broken = api_item(1, 'uri1')
      good = api_item(2, 'uri2')
      stub_api_page(0, [broken, good])
      stub_article_page(good)
      stub_request(:get, 'https://teletype.media/@jerry_ru/uri1')
        .to_return(status: 500)

      allow(source).to receive(:warn)

      articles = source.fetch.to_a

      expect(articles.map(&:id)).to eq(['2'])
      expect(source).to have_received(:warn).with(/failed to fetch article 1/)
    end

    it 'enriches cover_image from content like other sources' do
      stub_api_page(0, [api_item(1, 'uri1')])
      stub_article_page(api_item(1, 'uri1'))
      allow(FastImage).to receive(:size)
        .with('https://img3.teletype.media/files/22/f5/22f5b394-0142-43f3-96d5-dc955e05ff2f.jpeg')
        .and_return([1280, 853])

      article = source.fetch_latest.first

      expect(article.cover_image).to eq('https://img3.teletype.media/files/22/f5/22f5b394-0142-43f3-96d5-dc955e05ff2f.jpeg')
    end

    it 'forces utf-8 encoding on article page body' do
      item = api_item(1, 'uri1')
      stub_api_page(0, [item])
      stub_request(:get, 'https://teletype.media/@jerry_ru/uri1')
        .to_return(status: 200, body: File.binread(File.join(fixtures_dir, '8907723.html')),
                   headers: { 'Content-Type' => 'text/html' })

      article = source.fetch.first

      expect(article.content.encoding).to eq(Encoding::UTF_8)
      expect(article.title).to include('GitHub Pages')
    end

    it 'raises on api error' do
      stub_request(:get, 'https://teletype.media/api/blogs/uri/jerry_ru/articles?limit=10&last_article=0')
        .to_return(status: 500, body: 'boom')
      expect { source.fetch.to_a }.to raise_error(/Teletype API error: 500/)
    end
  end
end
