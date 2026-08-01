RSpec.describe Skriptorium::DevTo::Source do
  let(:me_fixture) { JSON.parse(File.read('test/fixtures/dev_to_me_articles.json')) }
  let(:article_1) { JSON.parse(File.read('test/fixtures/dev_to_me_article_1.json')) }
  let(:article_2) { JSON.parse(File.read('test/fixtures/dev_to_me_article_2.json')) }

  describe '#fetch_latest with api_key (me endpoint)' do
    let(:source) { described_class.new('api_key' => 'testkey123', 'limit' => 2) }

    before do
      allow(FastImage).to receive(:size).and_return([200, 100])
      stub_request(:get, 'https://dev.to/api/articles/me.json')
        .with(
          headers: { 'api-key' => 'testkey123' },
          query: { 'per_page' => '20' }
        )
        .to_return(
          status: 200,
          body: me_fixture.first(2).to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'fetches my articles with body_markdown' do
      articles = source.fetch_latest
      expect(articles.length).to eq(2)
      expect(articles[0].id).to eq(article_1['id'].to_s)
      expect(articles[0].title).to eq(article_1['title'])
      expect(articles[0].content).to include('![](https://img3.teletype.in/files/a3/78/a378884e-5416-4669-b2fb-a001bce9d848.png)')
      expect(articles[0].front_matter('title')).to eq(article_1['title'])
      expect(articles[0].slug).to eq(article_1['slug'])
    end
  end

  describe '#fetch_latest with username (public)' do
    let(:source) { described_class.new('username' => 'kinnalru', 'limit' => 2) }

    before do
      allow(FastImage).to receive(:size).and_return([200, 100])
    end

    let(:list_items) do
      [
        { 'id' => 4198697, 'title' => 'Syncerman', 'slug' => 'syncerman' },
        { 'id' => 2275835, 'title' => 'DevSecOps', 'slug' => 'devsecops' }
      ]
    end

    before do
      stub_request(:get, 'https://dev.to/api/articles.json')
        .with(query: { 'username' => 'kinnalru', 'per_page' => '20' })
        .to_return(status: 200, body: list_items.to_json, headers: { 'Content-Type' => 'application/json' })

      stub_request(:get, 'https://dev.to/api/articles/4198697.json')
        .to_return(status: 200, body: article_1.to_json, headers: { 'Content-Type' => 'application/json' })

      stub_request(:get, 'https://dev.to/api/articles/2275835.json')
        .to_return(status: 200, body: article_2.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    it 'fetches public articles with body_markdown via individual requests' do
      articles = source.fetch_latest
      expect(articles.length).to eq(2)
      expect(articles[0].title).to eq(article_1['title'])
      expect(articles[0].content).to include('![](https://img3.teletype.in/files/a3/78/a378884e-5416-4669-b2fb-a001bce9d848.png)')
      expect(articles[0].front_matter('title')).to eq(article_1['title'])
      expect(articles[1].title).to eq(article_2['title'])
    end
  end
end
