# frozen_string_literal: true

RSpec.describe Skriptorium::ImageUrls do
  describe '.all_image_urls' do
    it 'collects markdown image urls' do
      content = "Hello\n\n![alt](https://example.com/one.png)\n\n![two](https://example.com/two.jpg)"
      expect(described_class.all_image_urls(content)).to eq(
        ['https://example.com/one.png', 'https://example.com/two.jpg']
      )
    end

    it 'collects html img src' do
      content = 'Text <img src="https://example.com/big.jpg" width="200"> more'
      expect(described_class.all_image_urls(content)).to eq(['https://example.com/big.jpg'])
    end

    it 'prefers html img before markdown in order' do
      content = "![md](https://example.com/md.png)\n<img src=\"https://example.com/html.jpg\">"
      expect(described_class.all_image_urls(content)).to eq(
        ['https://example.com/html.jpg', 'https://example.com/md.png']
      )
    end

    it 'picks the largest variant from srcset' do
      content = '<img src="https://example.com/small.png" ' \
                'srcset="https://example.com/a.png 300w, https://example.com/b.png 1200w">'
      expect(described_class.all_image_urls(content)).to eq(
        ['https://example.com/small.png', 'https://example.com/b.png']
      )
    end

    it 'unwraps dev.to dynamic thumbnails to full resolution urls' do
      wrapped = 'https://media2.dev.to/dynamic/image/width=1000,fit=cover/https%3A%2F%2Fdev-to-uploads.s3.amazonaws.com%2Fuploads%2Farticles%2Fs4xvgxity0fxelhw4pp5.jpeg'
      content = "![cover](#{wrapped})"
      expect(described_class.all_image_urls(content)).to eq(
        ['https://dev-to-uploads.s3.amazonaws.com/uploads/articles/s4xvgxity0fxelhw4pp5.jpeg']
      )
    end

    it 'keeps query strings when unwrapping' do
      wrapped = 'https://media2.dev.to/dynamic/image/width=100/https%3A%2F%2Fexample.com%2Fpic.png%3Fv%3D2'
      expect(described_class.full_resolution_url(wrapped)).to eq('https://example.com/pic.png?v=2')
    end

    it 'filters by known extensions by default' do
      content = '[link](https://example.com/page.html) ![img](https://example.com/image.jpg)'
      expect(described_class.all_image_urls(content)).to eq(['https://example.com/image.jpg'])
    end

    it 'can skip extension filtering' do
      content = '![img](https://example.com/pic)'
      expect(described_class.all_image_urls(content, image_extensions: nil)).to eq(['https://example.com/pic'])
    end

    it 'returns unique urls preserving order' do
      content = '<img src="https://example.com/a.png"> ![x](https://example.com/a.png) ![y](https://example.com/b.png)'
      expect(described_class.all_image_urls(content)).to eq(
        ['https://example.com/a.png', 'https://example.com/b.png']
      )
    end

    it 'handles markdown image with title' do
      content = '![alt](https://example.com/one.png "The Title")'
      expect(described_class.all_image_urls(content)).to eq(['https://example.com/one.png'])
    end

    it 'returns empty array for content without images' do
      expect(described_class.all_image_urls('No images here')).to eq([])
      expect(described_class.all_image_urls(nil)).to eq([])
    end
  end

  describe '.image_candidates' do
    it 'pairs html img urls with their width attribute' do
      content = 'Text <img src="https://example.com/big.jpg" width="200"> more'
      expect(described_class.image_candidates(content)).to eq([['https://example.com/big.jpg', '200']])
    end

    it 'ignores non-numeric width attributes' do
      content = '<img src="https://example.com/big.jpg" width="100%">'
      expect(described_class.image_candidates(content)).to eq([['https://example.com/big.jpg', nil]])
    end

    it 'pairs markdown urls with nil width' do
      content = '![x](https://example.com/a.png)'
      expect(described_class.image_candidates(content)).to eq([['https://example.com/a.png', nil]])
    end

    it 'applies the width attribute to srcset variants of the same tag' do
      content = '<img src="https://example.com/small.png" srcset="https://example.com/b.png 1200w" width="200">'
      expect(described_class.image_candidates(content)).to eq(
        [['https://example.com/small.png', '200'], ['https://example.com/b.png', '200']]
      )
    end
  end

  describe '.full_resolution_url' do
    it 'unwraps percent-encoded original url' do
      url = 'https://media2.dev.to/dynamic/image/width=1000,height=420,fit=cover/https%3A%2F%2Fexample.com%2Forig.jpeg'
      expect(described_class.full_resolution_url(url)).to eq('https://example.com/orig.jpeg')
    end

    it 'returns plain url unchanged' do
      url = 'https://example.com/pic.png?w=100'
      expect(described_class.full_resolution_url(url)).to eq(url)
    end

    it 'returns nil for nil' do
      expect(described_class.full_resolution_url(nil)).to be_nil
    end
  end

  describe '.largest_srcset_url' do
    it 'picks the widest variant' do
      srcset = 'https://example.com/a.png 300w, https://example.com/c.png 1200w, https://example.com/b.png 800w'
      expect(described_class.largest_srcset_url(srcset)).to eq('https://example.com/c.png')
    end

    it 'picks highest density when x descriptors used' do
      srcset = 'https://example.com/a.png 1x, https://example.com/b.png 2x'
      expect(described_class.largest_srcset_url(srcset)).to eq('https://example.com/b.png')
    end

    it 'returns single entry' do
      expect(described_class.largest_srcset_url('https://example.com/a.png')).to eq('https://example.com/a.png')
    end

    it 'returns nil for empty srcset' do
      expect(described_class.largest_srcset_url('')).to be_nil
      expect(described_class.largest_srcset_url(nil)).to be_nil
    end
  end
end
