# OVERALL

Comprehensive project description, architecture, and CLI reference for `Skiptorium`.

---

## Overview

`Skiptorium` is a personal Ruby CLI utility that automates cross-platform article publishing. It fetches new articles from a single source and publishes them to multiple destinations, tracking published state across platforms without persistent storage.

---

## Purpose

1. Fetch latest articles from a configured source (Dev.to or RSS feed)
2. Detect which articles have not yet been published to each destination
3. Publish new articles to configured destinations in chronological order
4. Ensure idempotency — repeated runs do nothing if no new posts exist
5. Validate configuration before attempting sync operations

---

## Architecture

### Package Structure

```
skiptorium/
├── bin/
│   ├── skiptorium          # Main CLI entry point
│   └── google.rb           # OAuth helper for Blogger
├── lib/
│   ├── skiptorium.rb       # Main module, runner logic
│   ├── skiptorium/
│   │   ├── article.rb          # Article model
│   │   ├── base_source.rb      # Base class for sources
│   │   ├── base_destination.rb # Base class for destinations
│   │   ├── config.rb           # YAML config loader with ${ENV} interpolation
│   │   ├── version.rb          # Version constant
│   │   ├── dev_to/
│   │   │   ├── source.rb       # Dev.to source implementation
│   │   │   └── destination.rb  # Dev.to destination implementation
│   │   ├── rss/
│   │   │   └── source.rb       # RSS source implementation
│   │   ├── hashnode/
│   │   │   └── destination.rb  # Hashnode destination (Playwright)
│   │   ├── github_pages/
│   │   │   └── destination.rb  # GitHub Pages destination
│   │   ├── blogger/
│   │   │   └── destination.rb  # Blogger destination
│   │   └── local/
│   │       └── destination.rb  # Local file destination
├── spec/
│   ├── cli_spec.rb
│   ├── spec_helper.rb
│   └── skiptorium/
│       ├── article_spec.rb
│       ├── config_spec.rb
│       ├── destination/
│       │   ├── blogger_spec.rb
│       │   ├── dev_to_spec.rb
│       │   └── local_spec.rb
│       └── source/
│           ├── dev_to_spec.rb
│           └── rss_spec.rb
├── test/
│   └── fixtures/           # Real downloaded test data
├── guides/
│   ├── CODE_STYLE.md
│   └── OVERALL.md
├── specs/
│   └── TZ.md
├── config.yml.example
├── README.md
├── AGENTS.md
├── LICENSE
├── Makefile
└── skiptorium.gemspec
```

---

## Configuration

### Schema

```yaml
source:
  type: dev_to | rss
  # dev_to specific:
  username: <string>
  limit: <integer>
  # rss specific:
  url: <string>
  filter:
    front_matter:
      original_author: <string>

destinations:
  - type: dev_to
    api_key: ${DEV_TO_API_KEY}
    organization_id: null

  - type: hashnode
    username: ${HASHNODE_USERNAME}
    storage_state_path: ${HASHNODE_STORAGE_STATE_PATH}
    playwright_cli_executable_path: <path>

  - type: github_pages
    repo: ${GITHUB_REPO}
    token: ${GITHUB_TOKEN}
    branch: master
    path: _posts

  - type: blogger
    blog_id: ${BLOGGER_BLOG_ID}
    api_key: ${BLOGGER_API_KEY}
    client_id: ${BLOGGER_CLIENT_ID}
    client_secret: ${BLOGGER_CLIENT_SECRET}
    refresh_token: ${BLOGGER_REFRESH_TOKEN}

  - type: local
    path: ./local/
    format: md | html
```

### File Discovery Rules

- Default config path: `config.yml` in working directory
- Override with `--config <path>`
- Environment variables expanded at load time via `Config.load`

---

## CLI Reference

### Global Flags

| Flag | Short | Description |
| ---- | ----- | ----------- |
| `--config PATH` | `-c` | Path to configuration file |
| `--dry-run` | `-n` | Preview mode (no actual publishing) |
| `--verbose` | `-v` | Verbose logging output |
| `--help` | `-h` | Show help |

### Commands

| Command | Usage | Description |
| ------- | ----- | ----------- |
| `sync` | `skiptorium sync [options]` | Synchronize articles from source to destinations |
| `validate` | `skiptorium validate [options]` | Validate configuration file |
| `version` | `skiptorium version` | Print version string |
| `help` | `skiptorium help` | Print usage help |

### Examples

```bash
# Standard sync
skiptorium sync --config config.yml

# Dry-run preview
skiptorium sync --config config.yml --dry-run --verbose

# Validate config
skiptorium validate --config ./my-config.yml
```

---

## Exit Codes

| Code | Meaning |
| ---- | ------- |
| 0    | Success |
| 1    | General error (unknown command, config error, publish failure) |

---

## Corner Cases

- **Empty destinations list** — exits successfully after fetching articles
- **All articles already published** — no action taken, exits 0
- **Missing config file** — prints error and exits 1
- **Unknown source type** — raises `Skiptorium::Error`
- **Unknown destination type** — silently skipped (returns `nil`)
- **Playwright not installed** — `hashnode` destination will fail at runtime; gem builds without it
