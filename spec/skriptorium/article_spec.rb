RSpec.describe Skriptorium::Article do
  it 'creates an article with all attributes' do
    article = described_class.new(
      id: '123',
      title: 'Hello World',
      content: '# Test',
      tags: ['ruby'],
      canonical_url: 'https://example.com/post',
      published_at: DateTime.new(2023, 1, 1),
      slug: 'hello-world'
    )

    expect(article.id).to eq('123')
    expect(article.title).to eq('Hello World')
    expect(article.content).to eq('# Test')
    expect(article.tags).to eq(['ruby'])
    expect(article.canonical_url).to eq('https://example.com/post')
    expect(article.published_at).to eq(DateTime.new(2023, 1, 1))
    expect(article.slug).to eq('hello-world')
  end
end
