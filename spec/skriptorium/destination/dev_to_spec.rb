# frozen_string_literal: true

RSpec.describe Skriptorium::DevTo::Destination do
  let(:config) { { 'api_key' => 'devkey123' } }
  let(:destination) { described_class.new(config) }

  let(:article) do
    Skriptorium::Article.new(
      id: '999',
      title: 'Test Article',
      content: '# Hello',
      tags: %w[ruby test],
      canonical_url: 'https://example.com/test-article',
      published_at: DateTime.new(2023, 1, 1),
      slug: 'test-article'
    )
  end

  describe '#exists?' do
    context 'when article exists' do
      before do
        stub_request(:get, 'https://dev.to/api/articles/me.json')
          .with(
            headers: { 'api-key' => 'devkey123' },
            query: { 'per_page' => '20' }
          )
          .to_return(
            status: 200,
            body: [{ 'canonical_url' => 'https://example.com/test-article', 'title' => 'Other',
                     'slug' => 'other' }].to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns true' do
        expect(destination.exists?(article)).to be true
      end
    end

    context 'when article does not exist' do
      before do
        stub_request(:get, 'https://dev.to/api/articles/me.json')
          .with(
            headers: { 'api-key' => 'devkey123' },
            query: { 'per_page' => '20' }
          )
          .to_return(
            status: 200,
            body: [{ 'canonical_url' => 'https://other.com', 'title' => 'Other', 'slug' => 'other' }].to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns false' do
        expect(destination.exists?(article)).to be false
      end
    end
  end

  describe '#publish' do
    before do
      stub_request(:get, 'https://dev.to/api/articles/me.json')
        .with(
          headers: { 'api-key' => 'devkey123' },
          query: { 'per_page' => '20' }
        )
        .to_return(
          status: 200,
          body: [{ 'canonical_url' => 'https://other.com', 'title' => 'Other', 'slug' => 'other',
                   'body_markdown' => 'other' }].to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      stub_request(:post, 'https://dev.to/api/articles.json')
        .with(
          headers: {
            'api-key' => 'devkey123',
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 201,
          body: { 'url' => 'https://dev.to/test/test-article' }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'publishes the article' do
      expect { destination.publish(article) }.not_to raise_error
    end
  end
end
