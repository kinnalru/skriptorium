lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

require 'skriptorium/version'

Gem::Specification.new 'skriptorium' do |spec|
  spec.version       = Skriptorium::VERSION
  spec.authors       = ['Samoilenko Yuri']
  spec.email         = ['kinnalru@gmail.com']
  spec.summary       = 'Personal CLI tool for automatic article publishing.'
  spec.description   = 'Skriptorium fetches new articles from a single source and publishes them to multiple destinations such as dev.to, hashnode, GitHub Pages, Blogger and local files.'
  spec.homepage      = 'https://github.com/kinnalru/skriptorium'
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 3.0'

  spec.files         = Dir['bin/**/*', 'lib/**/*', 'Gemfile*', 'LICENSE', 'README.md',
                           'config.yml.example', 'test/fixtures/**/*']
  spec.bindir        = 'bin'
  spec.executables   = spec.files.grep(%r{^bin/skriptorium}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.add_development_dependency 'bundler', '~> 2.0', '>= 2.0.1'
  spec.add_development_dependency 'rspec', '~> 3.13'
  spec.add_development_dependency 'rubocop', '~> 1.75'
  spec.add_development_dependency 'webmock', '~> 3.26'

  spec.add_runtime_dependency 'activesupport', '~> 8.1'
  spec.add_runtime_dependency 'base64', '~> 0.3'
  spec.add_runtime_dependency 'faraday', '~> 2.14'
  spec.add_runtime_dependency 'faraday-follow_redirects', '~> 0.4'
  spec.add_runtime_dependency 'front_matter_parser', '~> 1.0'
  spec.add_runtime_dependency 'redcarpet', '~> 3.6'
  spec.add_runtime_dependency 'reverse_markdown', '~> 3.0'
  spec.add_runtime_dependency 'rss', '~> 0.3'
  spec.add_runtime_dependency 'russian', '~> 1.0'
  spec.add_runtime_dependency 'fastimage', '~> 2.4'
end
