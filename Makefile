# Makefile

.PHONY: build test lint fmt clean all install

GEMSPEC := skriptorium.gemspec
BINARY  := skriptorium
BUNDLER := bundle

# Default target
all: test build

# Install dependencies
install:
	$(BUNDLER) install

# Run tests
test:
	$(BUNDLER) exec rspec

# Run linter
lint:
	$(BUNDLER) exec rubocop lib/ bin/ spec/ || true

# Auto-format code
fmt:
	$(BUNDLER) exec rubocop -a lib/ bin/ spec/ || true

# Build gem
build:
	$(BUNDLER) exec gem build $(GEMSPEC)

# Clean build artifacts
clean:
	rm -f *.gem
	rm -rf pkg/

# Run CLI in development
run:
	$(BUNDLER) exec bin/$(BINARY) sync --config config.yml

# Dry-run
run-dry:
	$(BUNDLER) exec bin/$(BINARY) sync --config config.yml --dry-run

# Validate config
validate:
	$(BUNDLER) exec bin/$(BINARY) validate --config config.yml
