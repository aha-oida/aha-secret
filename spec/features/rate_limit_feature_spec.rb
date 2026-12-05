# frozen_string_literal: true

require 'spec_helper'
require 'timecop'

if ENV['CI']
  describe 'Rate Limiting' do
    def app
      @app
    end

    before(:all) do
      @previous_rate_limit = ENV['AHA_SECRET_RATE_LIMIT']
      @previous_rate_limit_period = ENV['AHA_SECRET_RATE_LIMIT_PERIOD']
      @previous_cache_store = Rack::Attack.cache.store
      @previous_throttles = Rack::Attack.throttles.dup
      @previous_attack_enabled = Rack::Attack.enabled

      ENV['AHA_SECRET_RATE_LIMIT'] = '3'
      ENV['AHA_SECRET_RATE_LIMIT_PERIOD'] = '60'
      AppConfig.reload!
      @app = build_capybara_app
      Rack::Attack.cache.store = Dalli::Client.new(
        AppConfig.memcache_url, namespace: "rate_limit_spec_#{SecureRandom.hex(8)}", serializer: JSON
      )
      Rack::Attack.enabled = true
    end

    after(:all) do
      if @previous_rate_limit.nil?
        ENV.delete('AHA_SECRET_RATE_LIMIT')
      else
        ENV['AHA_SECRET_RATE_LIMIT'] = @previous_rate_limit
      end

      if @previous_rate_limit_period.nil?
        ENV.delete('AHA_SECRET_RATE_LIMIT_PERIOD')
      else
        ENV['AHA_SECRET_RATE_LIMIT_PERIOD'] = @previous_rate_limit_period
      end

      AppConfig.reload!
      Rack::Attack.cache.store = @previous_cache_store
      Rack::Attack.throttles.replace(@previous_throttles)
      Rack::Attack.enabled = @previous_attack_enabled
    end

    around(:each) do |example|
      Timecop.freeze(Time.now) do
        example.run
      end
    end

    it 'blocks after 3 requests from the same IP' do
      3.times do
        get '/', {}, 'REMOTE_ADDR' => '1.2.3.4'
        expect(last_response.status).to eq(200)
      end
      get '/', {}, 'REMOTE_ADDR' => '1.2.3.4'
      expect(last_response.status).to eq(429)
      expect(last_response.body).to match(/Rate limit exceeded|429|Retry later/)

      get '/', {}, 'REMOTE_ADDR' => '1.2.3.5'
      expect(last_response.status).to eq(200)
    end

    it 'resets after period expiration' do
      3.times { get '/', {}, 'REMOTE_ADDR' => '1.2.3.6' }
      get '/', {}, 'REMOTE_ADDR' => '1.2.3.6'
      expect(last_response.status).to eq(429)

      Timecop.travel(Time.now + 61) do
        get '/', {}, 'REMOTE_ADDR' => '1.2.3.6'
        expect(last_response.status).to eq(200)
      end
    end
  end
end
