# Skriptorium

> Personal CLI tool for automatic article publishing across multiple platforms.

<div align="center">

[![AI-Assisted](https://img.shields.io/badge/AI-Assisted-10b981?style=flat-square&logo=robotframework&logoColor=white)](./AGENTS.md)
[![OpenCode](https://img.shields.io/badge/Built_with-OpenCode-6366f1?style=flat-square&logo=opencode&logoColor=white)](https://opencode.ai)
[![Primary](https://img.shields.io/badge/primary-Gitlab-fc6d26?style=flat-square&logo=git&logoColor=white)](https://gitlab.com/kinnalru/skriptorium)

[![Gem Version](https://img.shields.io/gem/v/skriptorium?style=flat-square&logo=ruby&logoColor=white)](https://rubygems.org/gems/skriptorium)
[![License](https://img.shields.io/gitlab/license/kinnalru/skriptorium?style=flat-square)](https://gitlab.com/kinnalru/skriptorium)
[![Contributors](https://img.shields.io/gitlab/contributors/kinnalru/skriptorium?style=flat-square)](https://gitlab.com/kinnalru/skriptorium/-/graphs/master)
[![Last Commit](https://img.shields.io/gitlab/last-commit/kinnalru/skriptorium?style=flat-square&logo=gitlab)](https://gitlab.com/kinnalru/skriptorium/-/commits/master)


</div>


---

## Features

- **Multi-source ingestion** — fetch articles from
  - **Dev.to** (Markdown)
  - **RSS feeds** (HTML)
- **Multi-platform publishing** — publish to **dev.to**, **hashnode**, **GitHub Pages**, **Blogger**, and **local files**
- **Idempotent sync** — re-runs do nothing when no new posts are available
- **Environment variable interpolation** — keep secrets out of config files with `${VAR}` syntax
- **Stable article identifiers** — detect already-published articles across all destinations
- **Dry-run mode** — preview what would be published without making changes
- **Built-in validation** — validate configuration before running sync

## Quick Start

```bash
# Run in dry-run mode to preview
skriptorium sync --config config.yml --dry-run
```

## Configuration

All settings live in a single YAML file (default: `config.yml`).
See [`config.yml.example`](config.yml.example) for a complete template.

Key points:
- Only **one** source can be configured
- Multiple destinations are supported
- Secrets use `${ENV_VAR}` interpolation — never hardcode API keys


## License

[MIT](LICENSE)
