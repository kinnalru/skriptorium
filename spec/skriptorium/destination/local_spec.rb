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
      tags: ['ruby', 'test'],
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
        File.write(File.join(tmp_dir, 'test_article.html'), '<html></html>')
      end

      it 'returns true' do
        expect(destination.exists?(article)).to be true
      end
    end
  end

  describe '#publish' do
    it 'saves article as HTML file' do
      expect { destination.publish(article) }.not_to raise_error

      file_path = File.join(tmp_dir, 'test_article.html')
      expect(File).to exist(file_path)
      content = File.read(file_path)
      expect(content).to include('<h1>Hello World</h1>')
      expect(content).to include('<p>This is a test.</p>')
    end

    it 'creates nested directories if needed' do
      nested = File.join(tmp_dir, 'nested', 'dir')
      dest = described_class.new('path' => nested)
      dest.publish(article)

      expect(File).to exist(File.join(nested, 'test_article.html'))
    end
  end
end
