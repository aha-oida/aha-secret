# frozen_string_literal: true

require 'ipaddr'
require 'json'
require 'mustermann'

# Applies per-operation IP access lists to the application's routes.
class AccessPolicy
  TYPES = %w[create read both].freeze
  CREATE_PATH = Mustermann.new('/')
  READ_PATH = Mustermann.new('/bins/:id')
  REVEAL_PATH = Mustermann.new('/bins/:id/reveal')

  def initialize(allowlist, blocklist, trusted_proxies: [])
    @allowlist = parse_list(allowlist, 'allowlist')
    @blocklist = parse_list(blocklist, 'blocklist')
    @trusted_proxies = parse_trusted_proxies(trusted_proxies)
  end

  def operation(request)
    path = request.path_info.sub(/\A\z/, '/')
    method = request.request_method
    return 'create' if %w[GET HEAD POST].include?(method) && CREATE_PATH.match(path)
    return 'read' if %w[GET HEAD].include?(method) && READ_PATH.match(path)
    return 'read' if method == 'PATCH' && REVEAL_PATH.match(path)

    nil
  end

  def client_ip(request)
    remote_addresses = split_addresses(request.get_header('REMOTE_ADDR'))
    return nil if remote_addresses.empty?

    remote_addresses.reverse_each { |ip| return ip unless trusted_proxy?(ip) }
    resolve_forwarded_ip(request.forwarded_for, remote_addresses.first)
  end

  def allowed?(ip, operation)
    allowed = rules_for(@allowlist, operation)
    blocked = rules_for(@blocklist, operation)
    return true if allowed.empty? && blocked.empty?

    address = parse_client_ip(ip)
    return false unless address

    !matching?(blocked, address) && (allowed.empty? || matching?(allowed, address))
  end

  private

  def parse_array(value, name)
    value = JSON.parse(value) if value.is_a?(String)
    raise ArgumentError, "#{name} must be an array" unless value.is_a?(Array)

    value
  rescue JSON::ParserError => e
    raise ArgumentError, "#{name} must be a JSON array: #{e.message}"
  end

  def parse_list(value, name)
    parse_array(value, name).map.with_index { |entry, index| parse_entry(entry, "#{name}[#{index}]") }
  end

  def parse_trusted_proxies(value)
    parse_array(value, 'trusted_proxies').map.with_index do |entry, index|
      parse_trusted_proxy(entry, "trusted_proxies[#{index}]")
    end
  end

  def parse_entry(entry, label)
    unless entry.is_a?(Hash) && (entry.keys - %w[ip type]).empty? && entry['ip'].is_a?(String)
      raise ArgumentError, "#{label} must contain an ip and optional type"
    end

    type = entry.fetch('type', 'both')
    raise ArgumentError, "#{label} has invalid type #{type.inspect}" unless TYPES.include?(type)

    { ip: normalize_ip(IPAddr.new(entry['ip'])), type: type }
  rescue IPAddr::Error => e
    raise ArgumentError, "#{label} has invalid ip: #{e.message}"
  end

  def parse_trusted_proxy(entry, label)
    raise ArgumentError, "#{label} must be an IP or CIDR string" unless entry.is_a?(String)

    normalize_ip(IPAddr.new(entry))
  rescue IPAddr::Error => e
    raise ArgumentError, "#{label} has invalid ip: #{e.message}"
  end

  def parse_client_ip(ip)
    return nil unless ip.is_a?(String) && !ip.include?('/')

    normalize_ip(IPAddr.new(ip))
  rescue IPAddr::Error
    nil
  end

  def normalize_ip(address)
    address.ipv4_mapped? ? address.native : address
  end

  def resolve_forwarded_ip(forwarded, fallback)
    return fallback if forwarded.nil? || forwarded.empty?

    forwarded.reverse_each { |ip| return ip unless trusted_proxy?(ip) }
    forwarded.first
  end

  def split_addresses(value)
    value ? value.strip.split(/[, \t]+/) : []
  end

  def trusted_proxy?(ip)
    return false if @trusted_proxies.empty?

    address = parse_client_ip(ip)
    return false unless address

    @trusted_proxies.any? { |proxy| proxy.include?(address) }
  end

  def rules_for(entries, operation)
    entries.select { |entry| [operation, 'both'].include?(entry[:type]) }
  end

  def matching?(entries, address)
    entries.any? { |entry| entry[:ip].include?(address) }
  end
end
