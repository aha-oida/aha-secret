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

  def initialize(allowlist, blocklist)
    @allowlist = parse_list(allowlist, 'allowlist')
    @blocklist = parse_list(blocklist, 'blocklist')
  end

  def operation(request)
    path = request.path_info.sub(/\A\z/, '/')
    method = request.request_method
    return 'create' if %w[GET HEAD POST].include?(method) && CREATE_PATH.match(path)
    return 'read' if %w[GET HEAD].include?(method) && READ_PATH.match(path)
    return 'read' if method == 'PATCH' && REVEAL_PATH.match(path)

    nil
  end

  def allowed?(ip, operation)
    allowed = rules_for(@allowlist, operation)
    blocked = rules_for(@blocklist, operation)
    return true if allowed.empty? && blocked.empty?
    return false if ip.to_s.include?('/')

    address = IPAddr.new(ip)
    !matching?(blocked, address) && (allowed.empty? || matching?(allowed, address))
  rescue IPAddr::Error, TypeError
    false
  end

  private

  def parse_list(value, name)
    value = JSON.parse(value) if value.is_a?(String)
    raise ArgumentError, "#{name} must be an array" unless value.is_a?(Array)

    value.map.with_index { |entry, index| parse_entry(entry, "#{name}[#{index}]") }
  rescue JSON::ParserError => e
    raise ArgumentError, "#{name} must be a JSON array: #{e.message}"
  end

  def parse_entry(entry, label)
    unless entry.is_a?(Hash) && (entry.keys - %w[ip type]).empty? && entry['ip'].is_a?(String)
      raise ArgumentError, "#{label} must contain an ip and optional type"
    end

    type = entry.fetch('type', 'both')
    raise ArgumentError, "#{label} has invalid type #{type.inspect}" unless TYPES.include?(type)

    { ip: IPAddr.new(entry['ip']), type: type }
  rescue IPAddr::Error => e
    raise ArgumentError, "#{label} has invalid ip: #{e.message}"
  end

  def rules_for(entries, operation)
    entries.select { |entry| [operation, 'both'].include?(entry[:type]) }
  end

  def matching?(entries, address)
    entries.any? { |entry| entry[:ip].include?(address) }
  end
end
