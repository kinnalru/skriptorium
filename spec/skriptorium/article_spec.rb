# frozen_string_literal: true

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

  describe '#published_at' do
    it 'normalizes non-utc datetime to utc on creation' do
      article = described_class.new(
        title: 'T',
        content: 'x',
        published_at: DateTime.parse('2026-08-02T12:22:16+03:00')
      )
      expect(article.published_at.strftime('%Y-%m-%d %H:%M:%S %z')).to eq('2026-08-02 09:22:16 +0000')
    end

    it 'defaults to now in utc' do
      article = described_class.new(title: 'T', content: 'x')
      expect(article.published_at.offset).to eq(Rational(0, 24))
    end
  end

  describe '.parse_date' do
    it 'converts parsed dates to utc' do
      expect(described_class.parse_date('2026-08-02T12:22:16+03:00')
        .strftime('%Y-%m-%d %H:%M:%S %z')).to eq('2026-08-02 09:22:16 +0000')
    end

    it 'accepts Time objects (e.g. rss gem pubDate)' do
      time = Time.parse('Fri, 31 Jul 2026 13:26:25 GMT')
      expect(described_class.parse_date(time)
        .strftime('%Y-%m-%d %H:%M:%S %z')).to eq('2026-07-31 13:26:25 +0000')
    end

    it 'accepts DateTime objects' do
      dt = DateTime.parse('2026-08-02T12:22:16+03:00')
      expect(described_class.parse_date(dt).strftime('%Y-%m-%d %H:%M:%S %z')).to eq('2026-08-02 09:22:16 +0000')
    end

    it 'accepts Date objects' do
      expect(described_class.parse_date(Date.new(2026, 8, 2))
        .strftime('%Y-%m-%d %H:%M:%S %z')).to eq('2026-08-02 00:00:00 +0000')
      expect(described_class.to_utc(Date.new(2026, 8, 2)).strftime('%Y-%m-%d %z')).to eq('2026-08-02 +0000')
    end

    it 'returns nil for invalid input' do
      expect(described_class.parse_date('garbage')).to be_nil
      expect(described_class.parse_date(nil)).to be_nil
    end
  end

  describe '#tags' do
    it 'normalizes tags to sorted and unique' do
      article = described_class.new(title: 'T', content: 'x', tags: %w[zebra beta beta alpha])
      expect(article.tags).to eq(%w[alpha beta zebra])
    end

    it 'handles nil and nested tags' do
      article = described_class.new(title: 'T', content: 'x', tags: [nil, %w[b a], 'a'])
      expect(article.tags).to eq(%w[a b])
    end
  end

  describe '#to_markdown front matter' do
    it 'formats dates in UTC' do
      article = described_class.new(
        title: 'T',
        content: 'x',
        published_at: DateTime.parse('2026-08-02T12:22:16+03:00')
      )
      md = article.to_markdown
      expect(md).to include("date: '2026-08-02 09:22:16 +0000'")
      expect(md).to include("published_at: '2026-08-02 09:22:16 +0000'")
    end

    it 'sorts front matter keys including overrides' do
      article = described_class.new(
        title: 'T',
        content: 'x',
        tags: ['z'],
        cover_image: 'https://example.com/a.png',
        published_at: DateTime.parse('2026-08-02T12:22:16+03:00')
      )
      md = article.to_markdown(published: true, layout: 'post')
      keys = md.scan(/^(\w+):/).flatten
      expect(keys).to eq(keys.sort)
      expect(keys).to include('published', 'layout')
    end

    it 'saves tags sorted and unique in front matter' do
      article = described_class.new(
        title: 'T',
        content: 'x',
        tags: %w[санкции блог санкции it блог]
      )
      md = article.to_markdown
      expect(md[/^tags:\n((?:- .*\n?)+)/, 1].lines.map(&:strip)).to eq(['- it', '- блог', '- санкции'])
    end
  end
end
