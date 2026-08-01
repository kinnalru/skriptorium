# Code Style Guidelines For Ruby

> Standard Ruby code style conventions for `Skiptorium` and all Ruby projects in this organization.

---

## General Principles

- Prefer **readability** over cleverness
- Follow **Ruby community conventions** (RuboCop defaults where applicable)
- Keep methods under **20 lines**
- Keep classes under **300 lines** where possible

---

## Naming Conventions

| Element       | Convention     | Example                    |
| ------------- | -------------- | -------------------------- |
| Classes       | `CamelCase`      | `ArticlePublisher`         |
| Modules       | `CamelCase`      | `Skiptorium::DevTo`        |
| Methods       | `snake_case`     | `fetch_latest`             |
| Variables     | `snake_case`     | `config_path`              |
| Constants     | `SCREAMING_SNAKE_CASE` | `HASHNODE_DRAFTS_URL` |
| Files         | `snake_case.rb`  | `base_destination.rb`      |
| Boolean methods | `snake_case?`  | `published?`               |
| Dangerous methods | `snake_case!` | `strip!`                   |

---

## Formatting

- **Indentation:** 2 spaces (no tabs)
- **Line length:** 120 characters maximum
- **Trailing whitespace:** trim
- **Final newline:** ensure every file ends with a blank line
- **Hash style:** prefer trailing commas in multi-line literals

```ruby
# Good
config = {
  type: 'dev_to',
  username: 'kinnalru',
}

# Bad
config = {
  type: 'dev_to',
  username: 'kinnalru'
}
```

---

## Documentation

- Document public APIs with **YARD-style** comments
- No documentation required for private methods unless complex

```ruby
# Fetches the latest articles from the source.
# @return [Array<Article>] list of new articles
# @raise [Error] if the source type is unknown
def fetch_latest
  # ...
end
```

---

## Error Handling

- Use custom error classes inheriting from `Skiptorium::Error`
- Prefer `raise` over `fail` for exceptions
- Catch specific errors; avoid bare `rescue`

```ruby
class Error < StandardError; end
class ConfigError < Error; end
class PublishError < Error; end
```

---

## Testing Conventions

- Use `RSpec` with `describe`/`it` blocks
- Prefer `expect(...).to` syntax
- Group related tests with `context`
- Use WebMock for HTTP stubbing
- Keep fixtures in `test/fixtures/`

```ruby
RSpec.describe Skiptorium::DevTo::Source do
  describe '#fetch_latest' do
    context 'with valid response' do
      it 'returns articles' do
        expect(source.fetch_latest).not_to be_empty
      end
    end
  end
end
```

---

## Module & Class Structure

- One class per file
- Nested modules use directory structure (`lib/skiptorium/dev_to/source.rb`)
- Base classes go in `lib/skiptorium/base_*.rb`

```ruby
module Skiptorium
  module DevTo
    class Source < BaseSource
      # implementation
    end
  end
end
```
