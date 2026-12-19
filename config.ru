# frozen_string_literal: true

require './config/environment'
require 'securerandom'
require 'rack/protection'
require 'rack/attack'
require 'dalli'
require_relative 'lib/aha_secret/version'
require_relative 'app/lib/access_policy'

# Migration check is done in config/environment.rb via Sequel::Migrator.check_current

# Log application version on startup
logger = Logger.new($stdout)
logger.info("AHA-Secret version: #{AhaSecret::VERSION}")

policy = AccessPolicy.new(
  AppConfig.allowlist,
  AppConfig.blocklist,
  trusted_proxies: AppConfig.trusted_proxies
)

use Rack::Protection::PathTraversal
use Rack::Protection::ContentSecurityPolicy
use Rack::Protection::FrameOptions
use Rack::Protection::XSSHeader
use Rack::MethodOverride
use Rack::Attack

Rack::Attack.blocklist('secret access policy') do |req|
  operation = policy.operation(req)
  operation && !policy.allowed?(policy.client_ip(req), operation)
end

Rack::Attack.blocklisted_responder = lambda do |req|
  operation = policy.operation(req)
  ApplicationController.render_forbidden(req, operation)
end

Rack::Attack.throttles.delete('requests by ip')
if AppConfig.memcache_url && !AppConfig.memcache_url.empty?
  options = { namespace: 'app_v1', serializer: JSON }
  Rack::Attack.cache.store = Dalli::Client.new(AppConfig.memcache_url, options)

  # if you want to test the rate limit configuration locally, you can set the AHA_SECRET_RATE_LIMIT
  # and AHA_SECRET_RATE_LIMIT_PERIOD environment variables to low values
  # (e.g., 3 requests per minute) and run the spec
  # AHA_SECRET_RATE_LIMIT=3 AHA_SECRET_RATE_LIMIT_PERIOD=60 CI=true bundle exec rspec spec/features/rate_limit_feature_spec.rb # rubocop:disable Layout/LineLength

  Rack::Attack.throttle(
    'requests by ip',
    limit: AppConfig.rate_limit,
    period: AppConfig.rate_limit_period
  ) do |req|
    req.ip unless ['127.0.0.1', '::1'].include?(req.ip) && ENV['RACK_ENV'] != 'test'
  end
end

use Rack::Session::Cookie,
    domain: ->(env) { Rack::Request.new(env).host },
    path: '/',
    expire_after: 3600 * 24,
    secret: AppConfig.session_secret
use Rack::Protection,
    use: %i[authenticity_token],
    except: %i[path_traversal frame_options xss_header],
    permitted_origins: AppConfig.permitted_origins

run ApplicationController
