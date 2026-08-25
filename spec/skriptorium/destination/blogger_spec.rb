# frozen_string_literal: true

RSpec.describe Skriptorium::Blogger::Destination do
  let(:config) do
    {
      'blog_id' => '123456789',
      'api_key' => 'blogger_api_key',
      'client_id' => 'client_id_123',
      'client_secret' => 'client_secret_456',
      'refresh_token' => 'refresh_token_789'
    }
  end
  let(:destination) { described_class.new(config) }

  let(:article) do
    Skriptorium::Article.new(
      id: '999',
      title: 'Test Article',
      content: '# Hello World\n\nThis is a test.',
      tags: %w[ruby test],
      canonical_url: 'https://example.com/test-article',
      published_at: DateTime.new(2023, 1, 1),
      slug: 'test-article'
    )
  end

  describe '#exists?' do
    context 'when article exists' do
      before do
        stub_request(:get, 'https://www.googleapis.com/blogger/v3/blogs/123456789/posts')
          .with(query: { 'key' => 'blogger_api_key', 'fetchBodies' => 'false', 'maxResults' => '50' })
          .to_return(
            status: 200,
            body: {
              'kind' => 'blogger#postList',
              'items' => [
                { 'id' => '1', 'title' => 'Test Article' },
                { 'id' => '2', 'title' => 'Other Article' }
              ]
            }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns true' do
        expect(destination.exists?(article)).to be true
      end
    end

    context 'when article does not exist' do
      before do
        stub_request(:get, 'https://www.googleapis.com/blogger/v3/blogs/123456789/posts')
          .with(query: { 'key' => 'blogger_api_key', 'fetchBodies' => 'false', 'maxResults' => '50' })
          .to_return(
            status: 200,
            body: {
              'kind' => 'blogger#postList',
              'items' => [
                { 'id' => '2', 'title' => 'Other Article' }
              ]
            }.to_json,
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
      stub_request(:post, 'https://oauth2.googleapis.com/token')
        .with(body: {
                'grant_type' => 'refresh_token',
                'refresh_token' => 'refresh_token_789',
                'client_id' => 'client_id_123',
                'client_secret' => 'client_secret_456'
              })
        .to_return(
          status: 200,
          body: { 'access_token' => 'new_access_token_abc', 'expires_in' => 3600 }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      stub_request(:post, 'https://www.googleapis.com/blogger/v3/blogs/123456789/posts')
        .with(
          headers: {
            'Authorization' => 'Bearer new_access_token_abc',
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 200,
          body: {
            'kind' => 'blogger#post',
            'id' => '777',
            'url' => 'https://testblog.blogspot.com/2023/01/test-article.html',
            'title' => 'Test Article'
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'refreshes token and publishes the article' do
      expect { destination.publish(article) }.not_to raise_error
    end

    it 'converts markdown content to HTML' do
      destination.publish(article)

      expect(WebMock).to have_requested(:post, 'https://www.googleapis.com/blogger/v3/blogs/123456789/posts')
        .with(body: /"content":"<h1>Hello World/)
    end
  end
end
