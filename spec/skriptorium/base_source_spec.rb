# frozen_string_literal: true

RSpec.describe Skriptorium::BaseSource do
  let(:source) { Class.new(described_class).new({}) }

  describe '#extract_cover_image' do
    it 'finds markdown image' do
      allow(FastImage).to receive(:size).with('https://example.com/image.png').and_return([200, 100])
      content = "Hello\n\n![alt](https://example.com/image.png)\n\nMore text"
      expect(source.extract_cover_image(content)).to eq('https://example.com/image.png')
    end

    it 'finds HTML img with width > 100' do
      content = 'Text <img src="https://example.com/big.jpg" width="200"> more'
      expect(source.extract_cover_image(content)).to eq('https://example.com/big.jpg')
    end

    it 'skips HTML img with width <= 100' do
      allow(FastImage).to receive(:size).with('https://example.com/small.jpg').and_return([50, 50])
      content = 'Text <img src="https://example.com/small.jpg" width="50"> ' \
                'more <img src="https://example.com/big.jpg" width="200">'
      expect(source.extract_cover_image(content)).to eq('https://example.com/big.jpg')
    end

    it 'prefers HTML over markdown' do
      content = "![md](https://example.com/md.png)\n<img src=\"https://example.com/html.jpg\" width=\"150\">"
      expect(source.extract_cover_image(content)).to eq('https://example.com/html.jpg')
    end

    it 'ignores non-image URLs' do
      allow(FastImage).to receive(:size).with('https://example.com/image.jpg').and_return([200, 100])
      content = '[link](https://example.com/page.html) ![img](https://example.com/image.jpg)'
      expect(source.extract_cover_image(content)).to eq('https://example.com/image.jpg')
    end

    it 'returns nil when no images' do
      expect(source.extract_cover_image('No images here')).to be_nil
    end

    context 'when FastImage is needed' do
      it 'uses FastImage for HTML img without width' do
        allow(FastImage).to receive(:size).with('https://example.com/large.png').and_return([200, 100])
        content = '<img src="https://example.com/large.png">'
        expect(source.extract_cover_image(content)).to eq('https://example.com/large.png')
      end

      it 'skips small image via FastImage' do
        allow(FastImage).to receive(:size).with('https://example.com/small.png').and_return([50, 50])
        allow(FastImage).to receive(:size).with('https://example.com/big.png').and_return([200, 100])
        content = '<img src="https://example.com/small.png"> <img src="https://example.com/big.png">'
        expect(source.extract_cover_image(content)).to eq('https://example.com/big.png')
      end

      it 'falls back to markdown when HTML images are too small' do
        allow(FastImage).to receive(:size).with('https://example.com/small.png').and_return([50, 50])
        allow(FastImage).to receive(:size).with('https://example.com/md.png').and_return([200, 100])
        content = '<img src="https://example.com/small.png">\n![md](https://example.com/md.png)'
        expect(source.extract_cover_image(content)).to eq('https://example.com/md.png')
      end
    end
  end

  describe '#enrich_article' do
    let(:article) do
      Skriptorium::Article.new(
        id: '1',
        title: 'Test',
        content: '![cover](https://example.com/cover.jpg)',
        cover_image: nil,
        markdown: true
      )
    end

    it 'sets cover_image from content when empty' do
      allow(FastImage).to receive(:size).with('https://example.com/cover.jpg').and_return([200, 100])
      enriched = source.enrich_article(article)
      expect(enriched.cover_image).to eq('https://example.com/cover.jpg')
    end

    it 'keeps existing cover_image' do
      article.cover_image = 'https://example.com/existing.png'
      enriched = source.enrich_article(article)
      expect(enriched.cover_image).to eq('https://example.com/existing.png')
    end
  end
end
