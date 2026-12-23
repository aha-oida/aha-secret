# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'IP access lists' do
  around do |example|
    original_env = ENV.to_hash
    original_locale = I18n.locale
    original_configuration = Rack::Attack.configuration
    original_cache = Rack::Attack.instance_variable_get(:@cache)
    original_enabled = Rack::Attack.enabled
    Rack::Attack.instance_variable_set(:@configuration, Rack::Attack::Configuration.new)
    Rack::Attack.instance_variable_set(:@cache, Rack::Attack::Cache.new)
    Rack::Attack.enabled = true
    ENV['AHA_SECRET_SESSION_SECRET'] = 'a' * 64
    ENV['AHA_SECRET_MEMCACHE_URL'] = ''
    ENV.delete('AHA_SECRET_ALLOWLIST')
    ENV.delete('AHA_SECRET_BLOCKLIST')
    ENV.delete('AHA_SECRET_TRUSTED_PROXIES')
    example.run
  ensure
    ENV.replace(original_env)
    AppConfig.reload!('test')
    I18n.locale = original_locale
    Rack::Attack.instance_variable_set(:@configuration, original_configuration)
    Rack::Attack.instance_variable_set(:@cache, original_cache)
    Rack::Attack.enabled = original_enabled
  end

  def build_app
    AppConfig.reload!('test')
    app, = Rack::Builder.parse_file(File.expand_path('../../config.ru', __dir__))
    Rack::Test::Session.new(Rack::MockSession.new(app))
  end

  it 'restricts creation without memcache while permitting reads and assets' do
    ENV['AHA_SECRET_ALLOWLIST'] = '[{"ip":"192.0.2.0/24","type":"create"}]'
    session = build_app
    bin = Bin.create(payload: 'encrypted')
    client = { 'REMOTE_ADDR' => '198.51.100.1' }

    session.get('/', {}, client)
    expect(session.last_response.status).to eq(403)
    expect(session.last_response.headers['content-security-policy']).to eq("default-src 'self'")
    expect(session.last_response.headers['x-frame-options']).to eq('SAMEORIGIN')
    expect(session.last_response.headers['x-content-type-options']).to eq('nosniff')
    expect(session.last_response.headers['x-xss-protection']).to eq('1; mode=block')
    expect(session.last_response.body).to include('<div id="main"', 'class="error-msg"', 'class="warning-sign"')
    expect(session.last_response.body).to include('Creating a secret is disabled')
    session.get('/other/%2e%2e', {}, client)
    expect(session.last_response.status).to eq(403)
    session.head('/', {}, client)
    expect(session.last_response.status).to eq(403)
    expect(session.last_response.body).to be_empty
    session.post('/', { bin: { payload: 'encrypted' } }, client)
    expect(session.last_response.status).to eq(403)
    expect(session.last_response.headers['x-content-type-options']).to eq('nosniff')
    expect(JSON.parse(session.last_response.body)).to include('msg' => /Creating a secret is disabled/)
    expect(Bin.count).to eq(1)
    session.get("/bins/#{bin.id}", {}, client)
    expect(session.last_response.status).to eq(200)
    session.get('/favicon.ico', {}, client)
    expect(session.last_response.status).to eq(200)
    session.get('/', {}, { 'REMOTE_ADDR' => '192.0.2.1' })
    expect(session.last_response.status).to eq(200)
  end

  it 'blocks both reveal requests and method overrides without deleting the secret' do
    ENV['AHA_SECRET_BLOCKLIST'] = '[{"ip":"198.51.100.0/24","type":"read"}]'
    session = build_app
    bin = Bin.create(payload: 'encrypted')
    client = { 'REMOTE_ADDR' => '198.51.100.1' }

    session.get("/bins/#{bin.id}", {}, client)
    expect(session.last_response.status).to eq(403)
    expect(session.last_response.body).to include('<div id="main"', 'class="error-msg"', 'class="warning-sign"')
    expect(session.last_response.body).to include('Reading secrets is disabled')
    session.get("/%62ins/#{bin.id}", {}, client)
    expect(session.last_response.status).to eq(403)
    session.patch("/bins/#{bin.id}/reveal", {}, client)
    expect(session.last_response.status).to eq(403)
    expect(JSON.parse(session.last_response.body)).to include('msg' => /Reading secrets is disabled/)
    session.patch("/bins/#{bin.id}/%72eveal", {}, client)
    expect(session.last_response.status).to eq(403)
    session.patch("/other/%2e%2e/bins/#{bin.id}/reveal", {}, client)
    expect(session.last_response.status).to eq(403)
    session.post("/bins/#{bin.id}/reveal", { '_method' => 'PATCH' }, client)
    expect(session.last_response.status).to eq(403)
    expect(Bin[bin.id]).not_to be_nil
    session.get('/', {}, client)
    expect(session.last_response.status).to eq(200)
  end

  it 'enforces localhost blocks even when rate limiting is enabled' do
    ENV['RACK_ENV'] = 'production'
    ENV['AHA_SECRET_MEMCACHE_URL'] = 'localhost:11211'
    ENV['AHA_SECRET_BLOCKLIST'] = '[{"ip":"127.0.0.1"}]'
    session = build_app
    allow(Rack::Attack.cache).to receive(:count).and_return(1)

    session.get('/', {}, { 'REMOTE_ADDR' => '127.0.0.1' })
    expect(session.last_response.status).to eq(403)
    session.get('/favicon.ico', {}, { 'REMOTE_ADDR' => '127.0.0.1' })
    expect(session.last_response.status).to eq(200)
    expect(Rack::Attack.cache).not_to have_received(:count)
  end

  it 'continues rate limiting non-local clients when memcache is enabled' do
    ENV['AHA_SECRET_MEMCACHE_URL'] = 'localhost:11211'
    session = build_app
    allow(Rack::Attack.cache).to receive(:count).and_return(1, 66)
    client = { 'REMOTE_ADDR' => '198.51.100.1' }

    session.get('/', {}, client)
    expect(session.last_response.status).to eq(200)
    session.get('/', {}, client)
    expect(session.last_response.status).to eq(429)
  end

  it 'fails to boot with an invalid environment override' do
    ENV['AHA_SECRET_ALLOWLIST'] = 'not-json'
    expect { build_app }.to raise_error(ArgumentError, /allowlist/)
  end

  it 'loads YAML lists and lets environment lists replace them' do
    raw = YAML.load_file(File.expand_path('../../config/config.yml', __dir__), aliases: true)
    raw['test']['blocklist'] = [{ 'ip' => '198.51.100.1', 'type' => 'create' }]
    allow(YAML).to receive(:load_file).and_return(raw)
    client = { 'REMOTE_ADDR' => '198.51.100.1' }

    session = build_app
    session.get('/', {}, client)
    expect(session.last_response.status).to eq(403)

    ENV['AHA_SECRET_BLOCKLIST'] = '[]'
    session = build_app
    session.get('/', {}, client)
    expect(session.last_response.status).to eq(200)
  end

  it 'uses the configured locale for denied requests' do
    ENV['AHA_SECRET_APP_LOCALE'] = 'de'
    ENV['AHA_SECRET_BLOCKLIST'] = '[{"ip":"198.51.100.1","type":"create"}]'
    session = build_app
    session.get('/', {}, { 'REMOTE_ADDR' => '198.51.100.1' })
    expect(session.last_response.status).to eq(403)
    expect(session.last_response.body).to include('Das Erstellen von Geheimnissen')
  end

  it 'resolves RFC1918 clients behind trusted proxies and ignores spoofed headers from untrusted peers' do
    ENV['AHA_SECRET_ALLOWLIST'] = '[{"ip":"192.168.0.0/24","type":"create"}]'
    ENV['AHA_SECRET_BLOCKLIST'] = '[{"ip":"192.168.0.42","type":"create"}]'
    ENV['AHA_SECRET_TRUSTED_PROXIES'] = '["127.0.0.1","10.0.0.1"]'
    session = build_app

    session.get('/', {}, {
      'REMOTE_ADDR' => '127.0.0.1',
      'HTTP_X_FORWARDED_FOR' => '203.0.113.1, 192.168.0.50, 10.0.0.1'
    })
    expect(session.last_response.status).to eq(200)

    session.get('/', {}, {
      'REMOTE_ADDR' => '127.0.0.1',
      'HTTP_X_FORWARDED_FOR' => '192.168.0.50, 192.168.0.42'
    })
    expect(session.last_response.status).to eq(403)

    session.get('/', {}, {
      'REMOTE_ADDR' => '192.168.0.42',
      'HTTP_X_FORWARDED_FOR' => '192.168.0.50'
    })
    expect(session.last_response.status).to eq(403)

    session.get('/', {}, { 'REMOTE_ADDR' => '::ffff:192.168.0.50' })
    expect(session.last_response.status).to eq(200)

    session.get('/', {}, { 'REMOTE_ADDR' => '::ffff:192.168.0.42' })
    expect(session.last_response.status).to eq(403)
  end

  it 'ignores forwarded headers by default when no trusted proxies are configured' do
    ENV['AHA_SECRET_BLOCKLIST'] = '[{"ip":"192.168.0.42","type":"create"}]'
    session = build_app

    session.get('/', {}, {
      'REMOTE_ADDR' => '192.168.0.42',
      'HTTP_X_FORWARDED_FOR' => '192.168.0.50'
    })
    expect(session.last_response.status).to eq(403)
  end

  it 'fails to boot with an invalid trusted_proxies override' do
    ENV['AHA_SECRET_TRUSTED_PROXIES'] = 'not-json'
    expect { build_app }.to raise_error(ArgumentError, /trusted_proxies/)
  end
end
