# frozen_string_literal: true

require 'tmpdir'

RSpec.describe Skriptorium::Local::Destination do
  let(:tmp_dir) { Dir.mktmpdir }
  let(:config) { { 'path' => tmp_dir } }
  let(:destination) { described_class.new(config) }

  let(:article) do
    Skriptorium::Article.new(
      id: '999',
      title: 'Test Article',
      content: "# Hello World\n\nThis is a test.",
      tags: %w[ruby test],
      canonical_url: 'https://example.com/test-article',
      published_at: DateTime.new(2023, 1, 1),
      slug: 'test-article'
    )
  end

  after do
    FileUtils.rm_rf(tmp_dir)
  end

  describe '#exists?' do
    context 'when file does not exist' do
      it 'returns false' do
        expect(destination.exists?(article)).to be false
      end
    end

    context 'when file exists' do
      before do
        File.write(File.join(tmp_dir, '2023-01-01-test_article.html'), '<html></html>')
      end

      it 'returns true' do
        expect(destination.exists?(article)).to be true
      end
    end
  end

  describe '#publish' do
    it 'saves article as HTML file' do
      expect { destination.publish(article) }.not_to raise_error

      file_path = File.join(tmp_dir, '2023-01-01-test_article.html')
      expect(File).to exist(file_path)
      content = File.read(file_path)
      expect(content).to include('<h1>Hello World</h1>')
      expect(content).to include('<p>This is a test.</p>')
    end

    it 'creates nested directories if needed' do
      nested = File.join(tmp_dir, 'nested', 'dir')
      dest = described_class.new('path' => nested)
      dest.publish(article)

      expect(File).to exist(File.join(nested, '2023-01-01-test_article.html'))
    end
  end

  describe '#publish with images' do
    let(:png_body) { "\x89PNG\r\n\x1A\n binary data".b }

    def image_stub(url, body: png_body, content_type: 'image/png', disposition: nil, status: 200)
      headers = { 'Content-Type' => content_type }
      headers['Content-Disposition'] = disposition if disposition
      stub_request(:get, url).to_return(status: status, body: body, headers: headers)
    end

    def publish_with(content, cover_image: nil)
      a = Skriptorium::Article.new(
        id: '999',
        title: 'Test Article',
        content: content,
        cover_image: cover_image,
        published_at: DateTime.new(2023, 1, 1),
        slug: 'test-article'
      )
      destination.publish(a)
    end

    it 'downloads markdown images into slug directory' do
      image_stub('https://example.com/img1.png')
      image_stub('https://example.com/img2.jpg', content_type: 'image/jpeg')

      publish_with("![one](https://example.com/img1.png)\n\n![two](https://example.com/img2.jpg)")

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'img1.png'))
      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'img2.jpg'))
      expect(File.binread(File.join(tmp_dir, '2023-01-01-test_article', 'img1.png'))).to eq(png_body)
    end

    it 'downloads html img images' do
      image_stub('https://example.com/html.png')

      publish_with('<p>Text</p><img src="https://example.com/html.png" width="200">')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'html.png'))
    end

    it 'saves cover_image as cover.ext' do
      image_stub('https://example.com/cover.jpeg', content_type: 'image/jpeg')

      publish_with('No images in text', cover_image: 'https://example.com/cover.jpeg')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'cover.jpg'))
    end

    it 'unwraps cover_image dev.to thumbnail to full resolution' do
      original = 'https://dev-to-uploads.s3.amazonaws.com/uploads/articles/cover.jpeg'
      image_stub(original, content_type: 'image/jpeg')

      wrapped = 'https://media2.dev.to/dynamic/image/width=420,fit=cover/https%3A%2F%2Fdev-to-uploads.s3.amazonaws.com%2Fuploads%2Farticles%2Fcover.jpeg'
      publish_with('No images in text', cover_image: wrapped)

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'cover.jpg'))
    end

    it 'unwraps dev.to thumbnails and downloads full resolution image' do
      original = 'https://dev-to-uploads.s3.amazonaws.com/uploads/articles/s4xvgxity0fxelhw4pp5.jpeg'
      image_stub(original, content_type: 'image/jpeg')

      publish_with('![cover](https://media2.dev.to/dynamic/image/width=1000,fit=cover/https%3A%2F%2Fdev-to-uploads.s3.amazonaws.com%2Fuploads%2Farticles%2Fs4xvgxity0fxelhw4pp5.jpeg)')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 's4xvgxity0fxelhw4pp5.jpeg'))
    end

    it 'uses utf-8 content-disposition filename' do
      image_stub('https://example.com/dl.png', disposition: "attachment; filename*=UTF-8''%D1%84%D0%BE%D1%82%D0%BE.png")

      publish_with('![x](https://example.com/dl.png)')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'фото.png'))
    end

    it 'falls back to plain content-disposition filename' do
      image_stub('https://example.com/dl.png', disposition: 'attachment; filename="custom name.png"')

      publish_with('![x](https://example.com/dl.png)')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'custom name.png'))
    end

    it 'uses content-type extension when url has none' do
      image_stub('https://example.com/get?id=1')

      publish_with('![x](https://example.com/get?id=1)')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'get.png'))
    end

    it 'does not overwrite file when name collides' do
      image_stub('https://example.com/a/photo.png')
      image_stub('https://example.com/b/photo.png')

      publish_with('![x](https://example.com/a/photo.png) ![y](https://example.com/b/photo.png)')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'photo.png'))
      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'photo-1.png'))
    end

    it 'skips existing image files' do
      image_stub('https://example.com/img1.png')
      FileUtils.mkdir_p(File.join(tmp_dir, '2023-01-01-test_article'))
      existing = File.join(tmp_dir, '2023-01-01-test_article', 'img1.png')
      File.write(existing, 'existing')

      expect { publish_with('![one](https://example.com/img1.png)') }.not_to raise_error
      expect(File.read(existing)).to eq('existing')
    end

    it 'skips non-image responses' do
      image_stub('https://example.com/page', content_type: 'text/html; charset=utf-8')

      expect { publish_with('![x](https://example.com/page)') }.not_to raise_error
      expect(Dir.children(File.join(tmp_dir, '2023-01-01-test_article'))).to be_empty
    end

    it 'follows redirects when downloading images' do
      stub_request(:get, 'https://teletype.media/files/cover.jpeg')
        .to_return(status: 302, headers: { 'Location' => 'https://cdn.example.com/files/cover.jpeg' })
      stub_request(:get, 'https://cdn.example.com/files/cover.jpeg')
        .to_return(status: 301, headers: { 'Location' => 'https://cdn2.example.com/real.png' })
      image_stub('https://cdn2.example.com/real.png')

      publish_with('![x](https://teletype.media/files/cover.jpeg)')

      expect(File).to exist(File.join(tmp_dir, '2023-01-01-test_article', 'real.png'))
    end

    it 'does not fail publish when download errors' do
      stub_request(:get, 'https://example.com/broken.png').to_return(status: 404)

      expect { publish_with('![x](https://example.com/broken.png)') }.not_to raise_error

      file_path = File.join(tmp_dir, '2023-01-01-test_article.html')
      expect(File).to exist(file_path)
    end
  end

  describe '#publish with rewrite_image_links' do
    let(:config) { { 'path' => tmp_dir, 'format' => 'html', 'rewrite_image_links' => true } }
    let(:destination) { described_class.new(config) }
    let(:png_body) { "\x89PNG\r\n\x1A\n binary data".b }

    def image_stub(url, body: png_body, content_type: 'image/png', disposition: nil, status: 200)
      headers = { 'Content-Type' => content_type }
      headers['Content-Disposition'] = disposition if disposition
      stub_request(:get, url).to_return(status: status, body: body, headers: headers)
    end

    def publish_with(content, cover_image: nil, format: 'html')
      dest = format == 'html' ? destination : described_class.new(config.merge('format' => format))
      a = Skriptorium::Article.new(
        id: '999',
        title: 'Test Article',
        content: content,
        cover_image: cover_image,
        published_at: DateTime.new(2023, 1, 1),
        slug: 'test-article',
        html: true
      )
      dest.publish(a)
      File.read(File.join(tmp_dir, "2023-01-01-test_article.#{format}"))
    end

    it 'rewrites html img src to downloaded file' do
      image_stub('https://example.com/img1.png')

      content = publish_with('<p>Text</p><img src="https://example.com/img1.png">')

      expect(content).to include('src="2023-01-01-test_article/img1.png"')
      expect(content).not_to include('https://example.com/img1.png')
    end

    it 'rewrites image wrapped in link when link points to the image' do
      image_stub('https://example.com/img1.png')

      content = publish_with('<a href="https://example.com/img1.png"><img src="https://example.com/img1.png"></a>')

      expect(content).to include('href="2023-01-01-test_article/img1.png"')
      expect(content).to include('src="2023-01-01-test_article/img1.png"')
    end

    it 'rewrites image inside link but keeps page links' do
      image_stub('https://example.com/img1.png')

      content = publish_with('<a href="https://example.com/page"><img src="https://example.com/img1.png"></a>')

      expect(content).to include('href="https://example.com/page"')
      expect(content).to include('src="2023-01-01-test_article/img1.png"')
    end

    it 'rewrites image inside link in markdown output' do
      image_stub('https://example.com/img1.png')

      content = publish_with('<a href="https://example.com/page"><img src="https://example.com/img1.png"></a>',
                             format: 'md')

      expect(content).to include('](2023-01-01-test_article/img1.png)')
      expect(content).to include('](https://example.com/page)')
    end

    it 'rewrites srcset entries' do
      image_stub('https://example.com/img1.png')
      image_stub('https://example.com/img2.png')

      content = publish_with('<img srcset="https://example.com/img1.png 300w, https://example.com/img2.png 800w">')

      expect(content).to include('srcset="https://example.com/img1.png 300w, 2023-01-01-test_article/img2.png 800w"')
    end

    it 'rewrites cover_image and image in front matter' do
      image_stub('https://example.com/cover.jpeg', content_type: 'image/jpeg')

      content = publish_with('<p>No images</p>', cover_image: 'https://example.com/cover.jpeg', format: 'md')

      expect(content).to include('cover_image: 2023-01-01-test_article/cover.jpg')
      expect(content).to include('image: 2023-01-01-test_article/cover.jpg')
      expect(content).not_to include('https://example.com/cover.jpeg')
    end

    it 'rewrites wrapped dev.to thumbnails' do
      original = 'https://dev-to-uploads.s3.amazonaws.com/uploads/articles/s4xvgxity0fxelhw4pp5.jpeg'
      image_stub(original, content_type: 'image/jpeg')
      wrapped = 'https://media2.dev.to/dynamic/image/width=1000,fit=cover/https%3A%2F%2Fdev-to-uploads.s3.amazonaws.com%2Fuploads%2Farticles%2Fs4xvgxity0fxelhw4pp5.jpeg'

      content = publish_with(%(<img src="#{wrapped}">))

      expect(content).to include('src="2023-01-01-test_article/s4xvgxity0fxelhw4pp5.jpeg"')
      expect(content).not_to include(wrapped)
    end

    it 'does not rewrite when option is disabled' do
      image_stub('https://example.com/img1.png')
      dest = described_class.new('path' => tmp_dir, 'format' => 'html')

      a = Skriptorium::Article.new(
        id: '999', title: 'Test Article', content: '<img src="https://example.com/img1.png">',
        published_at: DateTime.new(2023, 1, 1), slug: 'test-article', html: true
      )
      dest.publish(a)
      content = File.read(File.join(tmp_dir, '2023-01-01-test_article.html'))

      expect(content).to include('src="https://example.com/img1.png"')
    end
  end
end
