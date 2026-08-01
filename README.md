# Skiptorium

> Personal CLI tool for automatic article publishing across multiple platforms.

<div align="center">

[![Gem Version](https://img.shields.io/gem/v/skiptorium?style=flat-square&logo=ruby&logoColor=white)](https://rubygems.org/gems/skiptorium)
[![License](https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square&logo=open-source-initiative&logoColor=white)](LICENSE)
[![Commits](https://img.shields.io/github/last-commit/kinnalru/skiptorium?style=flat-square&logo=git&logoColor=white)](https://github.com/kinnalru/skiptorium/commits/master)
[![Ruby](https://img.shields.io/badge/ruby-3.0+-cc342d?style=flat-square&logo=ruby&logoColor=white)](https://www.ruby-lang.org)
[![RSpec](https://img.shields.io/badge/tests-rspec-brightgreen?style=flat-square&logo=checkmarx&logoColor=white)](spec/)

</div>

---

## Features

- **Multi-source ingestion** — fetch articles from **Dev.to** (Markdown) or **RSS feeds** (HTML)
- **Multi-platform publishing** — publish to **dev.to**, **hashnode**, **GitHub Pages**, **Blogger**, and **local files**
- **Idempotent sync** — re-runs do nothing when no new posts are available
- **Environment variable interpolation** — keep secrets out of config files with `${VAR}` syntax
- **Stable article identifiers** — detect already-published articles across all destinations
- **Dry-run mode** — preview what would be published without making changes
- **Built-in validation** — validate configuration before running sync

## Requirements

- [Ruby](https://www.ruby-lang.org/en/documentation/installation/) >= 3.0
- [Bundler](https://bundler.io/)
- (Optional) [Playwright](https://playwright.dev/) for hashnode browser automation

## Quick Start

```bash
# Clone the repository
git clone https://github.com/kinnalru/skiptorium.git
cd skiptorium

# Install dependencies
bundle install

# Copy and edit the example configuration
cp config.yml.example config.yml
# Edit config.yml with your API keys and destinations

# Run in dry-run mode to preview
bundle exec bin/skiptorium sync --config config.yml --dry-run

# Run the actual sync
bundle exec bin/skiptorium sync --config config.yml
```

## Configuration

All settings live in a single YAML file (default: `config.yml`).
See [`config.yml.example`](config.yml.example) for a complete template.

Key points:
- Only **one** source can be configured
- Multiple destinations are supported
- Secrets use `${ENV_VAR}` interpolation — never hardcode API keys

## CLI Commands

| Command    | Description                                            |
| ---------- | ------------------------------------------------------ |
| `sync`     | Synchronize latest articles from source to destinations |
| `validate` | Validate configuration file                           |
| `version`  | Show current version                                  |
| `help`     | Show usage help                                       |

### Global Options

| Flag             | Description                                |
| ---------------- | ------------------------------------------ |
| `-c, --config`   | Path to configuration file (default: `config.yml`) |
| `-n, --dry-run`  | Preview changes without publishing         |
| `-v, --verbose`  | Enable verbose output                     |
| `-h, --help`     | Show help for a command                   |

## License

[MIT](LICENSE)
