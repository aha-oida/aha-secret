# frozen_string_literal: true

require 'spec_helper'

feature 'IP access restrictions', type: :feature, js: true do
  around do |example|
    original_env = ENV.to_hash
    original_app = Capybara.app
    original_configuration = Rack::Attack.configuration
    original_cache = Rack::Attack.instance_variable_get(:@cache)
    original_enabled = Rack::Attack.enabled
    Rack::Attack.instance_variable_set(:@configuration, Rack::Attack::Configuration.new)
    Rack::Attack.instance_variable_set(:@cache, Rack::Attack::Cache.new)
    Rack::Attack.enabled = true
    ENV['AHA_SECRET_MEMCACHE_URL'] = ''
    ENV['AHA_SECRET_BLOCKLIST'] = '[{"ip":"198.51.100.1"}]'
    ENV['AHA_SECRET_TRUSTED_PROXIES'] = '["127.0.0.1","::1"]'
    AppConfig.reload!('test')
    Capybara.app = build_capybara_app
    example.run
  ensure
    Capybara.reset_sessions!
    Capybara.app = original_app
    ENV.replace(original_env)
    AppConfig.reload!('test')
    Rack::Attack.instance_variable_set(:@configuration, original_configuration)
    Rack::Attack.instance_variable_set(:@cache, original_cache)
    Rack::Attack.enabled = original_enabled
  end

  [false, true].each do |password_protected|
    scenario "shows an error when reveal is denied (password protected: #{password_protected})" do
      bin = Bin.create(payload: 'encrypted', has_password: password_protected)
      visit "/bins/#{bin.id}"
      page.driver.browser.headers.add('X-Forwarded-For' => '198.51.100.1')

      if password_protected
        fill_in 'passwd', with: 'password'
        click_button 'Unlock'
      else
        click_button 'Reveal'
      end

      expect(page).to have_content('Reading secrets is disabled for your IP address.')
      expect(page).not_to have_content('This message was deleted from the server')
      expect(Bin[bin.id]).not_to be_nil
    end
  end

  scenario 'shows an error when creation is denied after the page loads' do
    visit '/'
    page.driver.browser.headers.add('X-Forwarded-For' => '198.51.100.1')
    fill_in 'bin[payload]', with: 'test'
    click_button 'Create Secret'

    expect(page).to have_content('Creating a secret is disabled for your IP address.')
    expect(Bin.count).to eq(0)
  end

  scenario 'renders the forbidden page in the application layout when visiting the home page' do
    page.driver.browser.headers.add('X-Forwarded-For' => '198.51.100.1')
    visit '/'

    expect(page).to have_css('#main p.error-msg', text: 'Creating a secret is disabled for your IP address.')
    expect(page).to have_css('svg.warning-sign')
    expect(page).not_to have_button('Create Secret')
  end

  scenario 'renders the forbidden page in the application layout when visiting a secret page' do
    bin = Bin.create(payload: 'encrypted')
    page.driver.browser.headers.add('X-Forwarded-For' => '198.51.100.1')
    visit "/bins/#{bin.id}"

    expect(page).to have_css('#main p.error-msg', text: 'Reading secrets is disabled for your IP address.')
    expect(page).to have_css('svg.warning-sign')
    expect(page).not_to have_button('Reveal')
    expect(Bin[bin.id]).not_to be_nil
  end
end
