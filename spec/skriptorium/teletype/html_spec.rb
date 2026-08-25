# frozen_string_literal: true

RSpec.describe Skriptorium::Teletype::Html do
  def fixtures_dir
    File.expand_path('../../../test/fixtures/teletype', __dir__)
  end

  def example(name)
    File.read(File.join(fixtures_dir, name))
  end

  describe '.title' do
    it 'extracts title from h1' do
      expect(described_class.title(example('8907723.html')))
        .to eq('Наконец-то GitHub Pages (и GitLab Pages — для симметрии)')
    end

    it 'falls back to og:title when h1 is missing' do
      expect(described_class.title(example('8899369.html'))).to eq('Пост 30.07.2026')
    end
  end

  describe '.content' do
    let(:content) { described_class.content(example('8907723.html')) }

    it 'returns article body' do
      expect(content).to include('Давно присматривался к')
      expect(content).to start_with('<figure')
    end

    it 'unwraps noscript images' do
      expect(content).to include('<img src="https://img3.teletype.media/files/22/f5/22f5b394-0142-43f3-96d5-dc955e05ff2f.jpeg"')
      expect(content).not_to include('<noscript>')
    end

    it 'removes vue hydration noise' do
      expect(content).not_to include('<!--')
      expect(content).not_to include('<svg')
      expect(content).not_to include('<a name=')
      expect(content).not_to include('data-node-id')
      expect(content).not_to include('itemprop')
      expect(content).not_to include('<div class="loader">')
    end

    it 'keeps textual content and links' do
      expect(content).to include('<a href="https://pages.github.com/"')
    end

    it 'returns empty string for page without article' do
      expect(described_class.content('<html><body>No article here</body></html>')).to eq('')
    end
  end

  describe '.content with code blocks' do
    it 'converts pre with data-lang to fenced-style code tag' do
      content = described_class.content(example('6587988.html'))
      expect(content).to include('<pre><code class="language-shell">LC_ALL=ru_RU.UTF-8')
      expect(content).not_to include('data-lang')
    end

    it 'keeps line breaks inside code blocks' do
      content = described_class.content(example('8907723.html'))
      code = content[%r{<pre>.*?</pre>}m]
      expect(code).to include("gem &quot;github-pages&quot;, group: :jekyll_plugins\n")
    end

    it 'keeps data attributes inside code samples' do
      html = '<article class="article__content">' \
             '<pre data-lang="html">&lt;div data-foo=&quot;1&quot;&gt;hi&lt;/div&gt;</pre>' \
             '</article>'
      expect(described_class.content(html))
        .to eq('<pre><code class="language-html">&lt;div data-foo=&quot;1&quot;&gt;hi&lt;/div&gt;</code></pre>')
    end

    it 'keeps itemprop inside code samples' do
      html = '<article class="article__content">' \
             '<pre>&lt;span itemprop=&quot;name&quot;&gt;x&lt;/span&gt;</pre>' \
             '</article>'
      expect(described_class.content(html))
        .to eq('<pre><code>&lt;span itemprop=&quot;name&quot;&gt;x&lt;/span&gt;</code></pre>')
    end
  end

  describe '.content with embeds' do
    it 'replaces youtube iframe with watch link' do
      content = described_class.content(example('3918010.html'))
      expect(content).to include('<a href="https://www.youtube.com/watch?v=5q5W831KXb8">')
      expect(content).not_to include('<iframe')
    end

    it 'replaces twitter iframe with link' do
      content = described_class.content(example('2923225.html'))
      expect(content).to include('<a href="https://platform.twitter.com/embed/Tweet.html?id=1349987101236994048&amp;hideCard=false">')
      expect(content).not_to include('<iframe')
    end

    it 'drops data-uri iframes' do
      content = described_class.content(example('2948925.html'))
      expect(content).not_to include('elfsight')
      expect(content).not_to include('<iframe')
    end
  end

  describe '.canonical_url' do
    it 'extracts canonical url from head' do
      expect(described_class.canonical_url(example('8907723.html')))
        .to eq('https://teletype.media/@jerry_ru/x7lDs3PQUub')
    end
  end

  describe '.published_at' do
    it 'extracts article:published_time' do
      expect(described_class.published_at(example('8907723.html'))).to eq('2026-08-02T12:22:16.580Z')
    end

    it 'falls back to article:modified_time when published is missing' do
      html = '<meta property="article:modified_time" content="2021-02-11T05:16:14.109Z">'
      expect(described_class.published_at(html)).to eq('2021-02-11T05:16:14.109Z')
    end

    it 'matches meta tags with content-first attribute order' do
      html = <<~HTML
        <meta content="2026-08-02T12:22:16.580Z" property="article:published_time"/>
      HTML
      expect(described_class.published_at(html)).to eq('2026-08-02T12:22:16.580Z')
    end

    it 'returns nil when no meta tags' do
      expect(described_class.published_at('<html></html>')).to be_nil
    end
  end

  describe '.section' do
    it 'extracts topic name from article:section meta' do
      expect(described_class.section(example('8907723.html'))).to eq(['блог'])
      expect(described_class.section(example('6587988.html'))).to eq(['games'])
    end

    it 'returns empty array when section meta is missing' do
      expect(described_class.section(example('8866841.html'))).to eq([])
    end
  end
end
