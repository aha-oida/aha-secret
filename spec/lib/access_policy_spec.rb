# frozen_string_literal: true

require 'spec_helper'
require_relative '../../app/lib/access_policy'

RSpec.describe AccessPolicy do
  def entry(ip, type = 'both')
    { 'ip' => ip, 'type' => type }
  end

  it 'allows both operations when no lists are configured' do
    policy = described_class.new([], [])
    expect(policy.allowed?('192.0.2.1', 'create')).to be true
    expect(policy.allowed?('192.0.2.1', 'read')).to be true
  end

  it 'restricts only operations with an allowlist and gives blocklists precedence' do
    policy = described_class.new(
      [entry('192.0.2.0/24', 'create'), entry('2001:db8::/32', 'read')],
      [entry('192.0.2.7', 'create'), entry('2001:db8::5', 'both')]
    )
    expect(policy.allowed?('192.0.2.8', 'create')).to be true
    expect(policy.allowed?('192.0.2.7', 'create')).to be false
    expect(policy.allowed?('192.0.3.8', 'create')).to be false
    expect(policy.allowed?('2001:db8::4', 'read')).to be true
    expect(policy.allowed?('2001:db8::5', 'read')).to be false
    expect(policy.allowed?('2001:db9::1', 'read')).to be false
  end

  it 'defaults a missing type to both and accepts JSON configuration' do
    policy = described_class.new('[{"ip":"127.0.0.1"}]', [])
    expect(policy.allowed?('127.0.0.1', 'create')).to be true
    expect(policy.allowed?('127.0.0.2', 'read')).to be false
  end

  it 'fails closed for invalid client addresses when a rule applies' do
    policy = described_class.new([entry('192.0.2.0/24', 'create')], [])
    expect(policy.allowed?('not-an-ip', 'create')).to be false
    expect(policy.allowed?('192.0.2.1/24', 'create')).to be false
    expect(policy.allowed?('not-an-ip', 'read')).to be true
  end

  it 'normalizes IPv4-mapped IPv6 addresses against IPv4 allowlist and blocklist rules' do
    policy = described_class.new(
      [entry('192.0.2.0/24', 'create')],
      [entry('192.0.2.7', 'create'), entry('198.51.100.0/24', 'read')]
    )
    expect(policy.allowed?('::ffff:192.0.2.8', 'create')).to be true
    expect(policy.allowed?('::ffff:192.0.2.7', 'create')).to be false
    expect(policy.allowed?('::ffff:192.0.3.8', 'create')).to be false
    expect(policy.allowed?('::ffff:198.51.100.9', 'read')).to be false
    expect(policy.allowed?('::ffff:192.0.2.8', 'read')).to be true
  end

  it 'resolves client_ip from REMOTE_ADDR unless trusted_proxies are configured' do
    default_policy = described_class.new([], [])
    direct_private = Rack::Request.new(
      'REMOTE_ADDR' => '192.168.0.42',
      'HTTP_X_FORWARDED_FOR' => '192.168.0.5'
    )
    expect(default_policy.client_ip(direct_private)).to eq('192.168.0.42')

    proxy_policy = described_class.new([], [], trusted_proxies: '["127.0.0.1","10.0.0.0/24"]')
    behind_proxy = Rack::Request.new(
      'REMOTE_ADDR' => '127.0.0.1',
      'HTTP_X_FORWARDED_FOR' => '203.0.113.9, 192.168.0.50, 10.0.0.5'
    )
    expect(proxy_policy.client_ip(behind_proxy)).to eq('192.168.0.50')

    dual_stack_proxy = Rack::Request.new(
      'REMOTE_ADDR' => '::ffff:127.0.0.1',
      'HTTP_FORWARDED' => 'for=192.168.0.50'
    )
    expect(proxy_policy.client_ip(dual_stack_proxy)).to eq('192.168.0.50')
    expect(proxy_policy.client_ip(direct_private)).to eq('192.168.0.42')
    expect(proxy_policy.client_ip(Rack::Request.new('HTTP_X_FORWARDED_FOR' => '192.168.0.5'))).to be_nil
  end

  it 'rejects malformed configuration' do
    [nil, 42, 'null', '{}', 'invalid', [entry('invalid')], [entry('192.0.2.1', 'write')],
     [{ 'type' => 'create' }], [{ 'ip' => '192.0.2.1', 'typo' => 'create' }]].each do |value|
      expect { described_class.new(value, []) }.to raise_error(ArgumentError)
    end

    [nil, 42, 'null', '{}', 'invalid', [123], ['not-an-ip']].each do |value|
      expect { described_class.new([], [], trusted_proxies: value) }.to raise_error(ArgumentError)
    end
  end
end
