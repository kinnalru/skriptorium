# frozen_string_literal: true

RSpec.describe Skriptorium::DevTo::Source do
  let(:me_fixture) { JSON.parse(File.read('test/fixtures/dev_to_me_articles.json')) }
  let(:article1) { JSON.parse(File.read('test/fixtures/dev_to_me_article_1.json')) }
  let(:article2) { JSON.parse(File.read('test/fixtures/dev_to_me_article_2.json')) }

  describe '#fetch_latest with api_key (me endpoint)' do
    let(:source) { described_class.new('api_key' => 'testkey123', 'limit' => 2) }

    before do
      allow(FastImage).to receive(:size).and_return([200, 100])
    end

    def stub_me_page(page, items)
      stub_request(:get, 'https://dev.to/api/articles/me.json')
        .with(
          headers: { 'api-key' => 'testkey123' },
          query: { 'per_page' => '20', 'page' => page.to_s }
        )
        .to_return(
          status: 200,
          body: items.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'fetches my articles with body_markdown' do
      stub_me_page(1, me_fixture.first(2))
      articles = source.fetch_latest
      expect(articles.length).to eq(2)
      expect(articles[0].id).to eq(article1['id'].to_s)
      expect(articles[0].title).to eq(article1['title'])
      expect(articles[0].content).to include('![](https://img3.teletype.in/files/a3/78/a378884e-5416-4669-b2fb-a001bce9d848.png)')
      expect(articles[0].front_matter('title')).to eq(article1['title'])
      expect(articles[0].slug).to eq(article1['slug'])
    end

    it 'paginates until short page' do
      stub_me_page(1, me_fixture.first(20))
      stub_me_page(2, me_fixture.first(2))

      articles = source.fetch.to_a

      expect(articles.length).to eq(22)
      expect(articles.first.id).to eq(me_fixture.first['id'].to_s)
    end

    it 'stops on empty page' do
      stub_me_page(1, [])
      expect(source.fetch.to_a).to be_empty
    end

    it 'applies limit before fetching remaining pages' do
      stub_me_page(1, me_fixture.first(20))

      articles = source.fetch_latest

      expect(articles.length).to eq(2)
      expect(a_request(:get, 'https://dev.to/api/articles/me.json')
        .with(query: { 'per_page' => '20', 'page' => '2' })).not_to have_been_made
    end

    it 'raises on api error' do
      stub_request(:get, 'https://dev.to/api/articles/me.json')
        .with(query: { 'per_page' => '20', 'page' => '1' })
        .to_return(status: 500, body: 'boom')
      expect { source.fetch.to_a }.to raise_error(/Dev.to API error: 500/)
    end
  end

  describe '#fetch_latest with username (public)' do
    let(:source) { described_class.new('username' => 'kinnalru', 'limit' => 2) }

    let(:list_items) do
      [
        { 'id' => 4_198_697, 'title' => 'Syncerman', 'slug' => 'syncerman' },
        { 'id' => 2_275_835, 'title' => 'DevSecOps', 'slug' => 'devsecops' }
      ]
    end

    def stub_list_page(page, items)
      stub_request(:get, 'https://dev.to/api/articles.json')
        .with(query: { 'username' => 'kinnalru', 'per_page' => '20', 'page' => page.to_s })
        .to_return(status: 200, body: items.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    def stub_article_detail(id, body = nil)
      stub_request(:get, "https://dev.to/api/articles/#{id}.json")
        .to_return(status: 200, body: (body || article1).to_json, headers: { 'Content-Type' => 'application/json' })
    end

    before do
      allow(FastImage).to receive(:size).and_return([200, 100])

      stub_list_page(1, list_items)
      stub_article_detail(4_198_697, article1)
      stub_article_detail(2_275_835, article2)
    end

    it 'fetches public articles with body_markdown via individual requests' do
      articles = source.fetch_latest
      expect(articles.length).to eq(2)
      expect(articles[0].title).to eq(article1['title'])
      expect(articles[0].content).to include('![](https://img3.teletype.in/files/a3/78/a378884e-5416-4669-b2fb-a001bce9d848.png)')
      expect(articles[0].front_matter('title')).to eq(article1['title'])
      expect(articles[1].title).to eq(article2['title'])
    end

    it 'fetches article details lazily up to limit' do
      items = [
        { 'id' => 4_198_697, 'title' => 'A', 'slug' => 'a' },
        { 'id' => 2_275_835, 'title' => 'B', 'slug' => 'b' },
        { 'id' => 1001, 'title' => 'C', 'slug' => 'c' },
        { 'id' => 1002, 'title' => 'D', 'slug' => 'd' }
      ]
      stub_list_page(1, items)
      stub_article_detail(1001, article1)
      stub_article_detail(1002, article2)

      articles = source.fetch_latest

      expect(articles.length).to eq(2)
      expect(a_request(:get, 'https://dev.to/api/articles/4198697.json')).to have_been_made.once
      expect(a_request(:get, 'https://dev.to/api/articles/2275835.json')).to have_been_made.once
      expect(a_request(:get, 'https://dev.to/api/articles/1001.json')).not_to have_been_made
      expect(a_request(:get, 'https://dev.to/api/articles/1002.json')).not_to have_been_made
    end

    it 'skips article when its page fails to load' do
      stub_request(:get, 'https://dev.to/api/articles/2275835.json')
        .to_return(status: 500)

      allow(source).to receive(:warn)

      articles = source.fetch.to_a

      expect(articles.map(&:id)).to eq(['4198697'])
      expect(source).to have_received(:warn).with(/failed to fetch article 2275835/)
    end
  end
end
