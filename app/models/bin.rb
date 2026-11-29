# frozen_string_literal: true

# A bin is the model that stores the encrypted secret.
# It has a payload, which is the encrypted secret, and an id, which is the unique identifier for the bin.
# Bins are only temporary and thrown away after expiry or reveal.
class Bin < Sequel::Model
  plugin :validation_helpers
  plugin :timestamps, update_on_create: true
  plugin :defaults_setter # Use database defaults for columns

  # Set the primary key (custom ID)
  set_primary_key :id
  unrestrict_primary_key

  SEVEN_DAY_LIMIT_SECONDS = 7 * 24 * 60 * 60
  # Anchor-free lowercase UUID required by Mustermann
  # Use outside of Mustermann with anchor-free match:
  # id.match?(/\A#{Bin::UUID_PATTERN}\z/)
  UUID_PATTERN = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/

  # Validation
  def validate
    super
    validates_presence %i[payload expire_date]
    validates_max_length AppConfig.calc_max_length, :payload

    # Validate expire_date is not more than 7 days in the future
    return unless expire_date && expire_date > (Time.now.utc + SEVEN_DAY_LIMIT_SECONDS)

    errors.add(:expire_date, "can't be bigger than 7 days")
  end

  # Instance methods
  def expired?
    expire_date < Time.now.utc
  end

  def password?
    !!self[:has_password]
  end
  alias has_password? password?

  # Dataset methods (class-level query methods)
  dataset_module do
    def expired
      where { expire_date < Time.now.utc }
    end

    def cleanup!
      # there are no callbacks on delete, so this is more efficient than calling destroy
      expired.delete
    end
  end

  # Hooks
  def before_validation
    super
    self.expire_date = Time.now.utc + SEVEN_DAY_LIMIT_SECONDS unless values.key?(:expire_date)
  end

  def before_create
    super
    self.id ||= generate_unique_id
  end

  private

  def generate_unique_id
    require 'securerandom'
    SecureRandom.uuid
  end
end
