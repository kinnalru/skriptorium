# frozen_string_literal: true

begin
  require 'playwright'
rescue LoadError
  # playwright-ruby-client is an optional dependency
end
require 'faraday'

module Skriptorium
  module Hashnode
    class Destination < BaseDestination
      HASHNODE_DRAFTS_URL = 'https://hashnode.com/drafts'

      def initialize(config)
        super
        @storage_state_path = config['storage_state_path']
        @username = config['username']
        @playwright_cli_path = config['playwright_cli_executable_path']
      end

      def exists?(article)
        url = article_url(article)
        puts 1111
        puts url
        response = Faraday.head(url, nil,
                                { 'User-Agent' => 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36' })
        puts response.body
        puts response.status
        puts 2222
        response.success? && response.status == 200
      rescue StandardError
        false
      end

      def publish(article)
        raise 'Article already published!' if exists?(article)

        with_page do |page|
          publish_via_browser(page, article)
        end
      end

      private

      def article_url(article)
        slug = article.slug || article.stable_slug
        "https://#{@username}.hashnode.dev/#{slug}"
      end

      def with_page
        Playwright.create(playwright_cli_executable_path: @playwright_cli_path) do |playwright|
          playwright.chromium.launch(headless: true) do |browser|
            context = browser.new_context(storageState: @storage_state_path)
            page = context.new_page
            yield page
          end
        end
      end

      def publish_via_browser(page, article)
        page.goto(HASHNODE_DRAFTS_URL)
        page.wait_for_load_state(state: 'networkidle')

        click_new(page)
        page.wait_for_url(%r{/draft/}, timeout: 15_000)
        wait_for_editor(page)

        fill_title(page, article.title)
        fill_content(page, article.content)

        click_publish(page)

        # Configure Discovery settings
        configure_discovery(page, article)

        puts "  Published to Hashnode: #{article_url(article)}"
      end

      def click_new(page)
        new_btn = page.locator('button:has-text("New")').first
        new_btn.wait_for(state: 'visible', timeout: 10_000)
        new_btn.click
      rescue Playwright::TimeoutError
        raise 'Hashnode: Could not find "New" button on drafts page. Check if you are logged in.'
      end

      def wait_for_editor(page)
        page.locator('textarea[placeholder="Article Title..."]').wait_for(state: 'visible', timeout: 15_000)
      rescue Playwright::TimeoutError
        raise 'Hashnode: Editor did not load after clicking New. Check your connection.'
      end

      def fill_title(page, title)
        title_input = page.locator('textarea[placeholder="Article Title..."]').first
        title_input.wait_for(state: 'visible', timeout: 10_000)
        title_input.fill(title)
      rescue Playwright::TimeoutError
        raise 'Hashnode: Could not find title input field. Check if you are logged in and the editor loaded correctly.'
      end

      def fill_content(page, content)
        editor = page.locator('textarea[placeholder="Start writing markdown..."]').first
        editor.wait_for(state: 'visible', timeout: 10_000)
        editor.fill(content)
      rescue Playwright::TimeoutError
        raise 'Hashnode: Could not find content editor. Check if the studio page loaded correctly.'
      end

      def click_publish(page)
        # Click toolbar Publish to open Draft settings panel
        toolbar_publish = page.locator('header button:has-text("Publish")').first
        toolbar_publish.wait_for(state: 'visible', timeout: 10_000)
        toolbar_publish.click

        page.wait_for_timeout(2000)
      rescue Playwright::TimeoutError
        raise 'Hashnode: Could not find or click publish button.'
      end

      def configure_discovery(page, article)
        # Click Discovery tab
        discovery_tab = page.locator('button:has-text("Discovery")').first
        discovery_tab.wait_for(state: 'visible', timeout: 10_000)
        discovery_tab.click
        page.wait_for_timeout(1500)

        # Set slug
        fill_slug(page, article.slug || article.stable_slug)

        # Fill tags
        fill_tags_in_panel(page, article.tags) if article.tags&.any?

        # Click final Publish in panel
        panel_publish = page.locator('button:has-text("Publish")').last
        panel_publish.wait_for(state: 'visible', timeout: 10_000)
        panel_publish.click

        # Wait for post-publish navigation
        page.wait_for_timeout(5000)
      rescue Playwright::TimeoutError
        raise 'Hashnode: Could not complete Discovery/Publish flow.'
      end

      def fill_slug(page, slug)
        # Click Edit next to slug
        edit_btn = page.locator('button:has-text("Edit")').first
        edit_btn.wait_for(state: 'visible', timeout: 5000)
        edit_btn.click
        page.wait_for_timeout(1000)

        # Find slug input via JavaScript (CSS selectors don't match default type="text")
        page.evaluate(<<~JS)
          (function() {
            var inputs = Array.from(document.querySelectorAll('input'));
            var slugInput = inputs.find(function(i) {
              return i.type === 'text' && !i.placeholder && i.offsetParent !== null;
            });
            if (slugInput) {
              slugInput.setAttribute('data-testid', 'slug-input');
            }
          })()
        JS

        slug_input = page.locator('[data-testid="slug-input"]').first
        slug_input.wait_for(state: 'visible', timeout: 5000)
        slug_input.fill(slug)

        # Click Save
        save_btn = page.locator('button:has-text("Save")').first
        save_btn.click
        page.wait_for_timeout(1000)
      rescue Playwright::TimeoutError
        # Slug is optional, ignore errors
      end

      def fill_tags_in_panel(page, tags)
        tags_input = page.locator('input[placeholder="Type to add tags"]').first
        return unless tags_input.visible?

        tags.each do |tag|
          tags_input.fill(tag)
          tags_input.press('Enter')
          page.wait_for_timeout(500)
        end
      rescue Playwright::TimeoutError
        # Tags are optional, ignore errors
      end
    end
  end
end
