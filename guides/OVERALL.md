# OVERALL

Comprehensive project description, architecture, and CLI reference for `Skriptorium`.

---

## Overview

`Skriptorium` is a personal Ruby CLI utility that automates cross-platform article publishing. It fetches new articles from a single source and publishes them to multiple destinations, tracking published state across platforms without persistent storage.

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
skriptorium/
├── bin/
│   ├── skriptorium          # Main CLI entry point
│   └── google.rb           # OAuth helper for Blogger
├── lib/
│   ├── skriptorium.rb       # Main module, runner logic
│   ├── skriptorium/
│   │   ├── article.rb          # Article model
│   │   ├── image_urls.rb       # Image URL extraction (HTML/Markdown) + full resolution resolving
│   │   ├── base_source.rb      # Base class for sources
│   │   ├── base_destination.rb # Base class for destinations
│   │   ├── config.rb           # YAML config loader with ${ENV} interpolation
│   │   ├── version.rb          # Version constant
│   │   ├── dev_to/
│   │   │   ├── source.rb       # Dev.to source implementation
│   │   │   └── destination.rb  # Dev.to destination implementation
│   │   ├── rss/
│   │   │   └── source.rb       # RSS source implementation
│   │   ├── teletype/
│   │       ├── html.rb         # Teletype article page parser (Vue noise cleanup)
│   │       └── source.rb       # Teletype source implementation
│   │   ├── hashnode/
│   │   │   └── destination.rb  # Hashnode destination (Playwright)
│   │   ├── github_pages/
│   │   │   └── destination.rb  # GitHub Pages destination
│   │   ├── blogger/
│   │   │   └── destination.rb  # Blogger destination
│   │   └── local/
│   │       └── destination.rb  # Local file destination (article file + images in <slug>/ dir)
├── spec/
├── test/
│   └── fixtures/           # Real downloaded test data
├── guides/
│   ├── CODE_STYLE.md
│   └── OVERALL.md
├── specs/
├── config.yml.example
├── README.md
├── AGENTS.md
├── LICENSE
├── Makefile
└── skriptorium.gemspec
```

---

## Configuration


## CLI Reference

### Global Flags

| Flag            | Short | Description                         |
| --------------- | ----- | ----------------------------------- |
| `--config PATH` | `-c`  | Path to configuration file          |
| `--dry-run`     | `-n`  | Preview mode (no actual publishing) |
| `--verbose`     | `-v`  | Verbose logging output              |
| `--help`        | `-h`  | Show help                           |

### Commands

| Command    | Usage                           | Description                                      |
| ---------- | ------------------------------- | ------------------------------------------------ |
| `sync`     | `skriptorium sync [options]`     | Synchronize articles from source to destinations |
| `validate` | `skriptorium validate [options]` | Validate configuration file                      |
| `version`  | `skriptorium version`            | Print version string                             |
| `help`     | `skriptorium help`               | Print usage help                                 |

### Examples

```bash
# Standard sync
skriptorium sync --config config.yml

# Dry-run preview
skriptorium sync --config config.yml --dry-run --verbose

# Validate config
skriptorium validate --config ./my-config.yml
```

---

## Exit Codes

| Code | Meaning                                                        |
| ---- | -------------------------------------------------------------- |
| 0    | Success                                                        |
| 1    | General error (unknown command, config error, publish failure) |

---

## Corner Cases

- **Empty destinations list** — exits successfully after fetching articles
- **All articles already published** — no action taken, exits 0
- **Missing config file** — prints error and exits 1
- **Unknown source type** — raises `Skriptorium::Error`
- **Unknown destination type** — silently skipped (returns `nil`)
- **Playwright not installed** — `hashnode` destination will fail at runtime; gem builds without it
