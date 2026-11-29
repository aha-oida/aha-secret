# frozen_string_literal: true

require 'securerandom'
require_relative 'spec_helper'
include Helpers

def app
  ApplicationController
end

describe ApplicationController do
  it 'responds with a welcome message' do
    get '/'
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include('AHA-Secret')
  end

  describe 'locale precedence' do
    around(:each) do |example|
      original_env = ENV.to_hash.dup
      original_locale = I18n.locale

      example.run

      ENV.replace(original_env)
      AppConfig.reload!('test')
      I18n.locale = original_locale
    end

    it 'uses AHA_SECRET_APP_LOCALE over APP_LOCALE for I18n.locale' do
      # This test should fail until we fix the controller logic
      ENV['APP_LOCALE'] = 'en'
      ENV['AHA_SECRET_APP_LOCALE'] = 'de'
      AppConfig.reload!('test')

      get '/'
      expect(I18n.locale.to_s).to eq('de'), 'AHA_SECRET_APP_LOCALE should take precedence over APP_LOCALE'
    end
  end

  it 'saves a new bin' do
    post '/', bin: { payload: 'Hello, World!' }
    expect(last_response.status).to eq(200)
    expect(Bin.count).to eq(1)
    expect(JSON.parse(last_response.body)).to include('id' => Bin.first.id)
  end

  it 'saves a new bin with a retention time of 7 days' do
    post '/', bin: { payload: 'Hello, World!' }, retention: (7*24*60).to_s
    expect(last_response.status).to eq(200)
    expect(Bin.count).to eq(1)
  end

  it 'does not save a new bin without a payload' do
    post '/', bin: { payload: '' }
    expect(last_response.status).to eq(422)
    expect(Bin.count).to eq(0)
  end

  it 'does not save a new bin with a payload that is too long' do
    post '/', bin: { payload: 'a' * (AppConfig.calc_max_length + 1) }
    expect(last_response.status).to eq(422)
    expect(Bin.count).to eq(0)
  end

  it 'does not save a new bin with expire_date greater than 7days' do
    # 7 days in minutes = 10080, so use 10081
    post '/', bin: { payload: 'a'}, retention: (7*24*60 + 1).to_s
    expect(last_response.status).to eq(422)
    expect(Bin.count).to eq(0)
  end

  it 'deletes bin and returns payload on reveal' do
    bin = Bin.create(payload: 'Hello, World!')
    patch "/bins/#{bin.id}/reveal"
    expect(last_response.status).to eq(200)
    expect(JSON.parse(last_response.body)).to include('payload' => 'Hello, World!')
    expect(Bin.count).to eq(0)
  end

  it 'shows a bin' do
    bin = Bin.create(payload: 'Hello, World!')
    get "/bins/#{bin.id}"
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include("#{bin.id}")
  end

  it 'returns 404 if bin does not exist' do
    get "/bins/#{SecureRandom.uuid}"
    expect(last_response.status).to eq(404)
  end

  it 'shows a not found page' do
    get "/bins/#{SecureRandom.uuid}"
    expect(last_response.body).to include('This entry was not found. Maybe the retention time has already expired')
  end

  it 'returns 422 if bin does not exist on reveal' do
    patch "/bins/#{SecureRandom.uuid}/reveal"
    expect(last_response.status).to eq(422)
  end

  describe 'UUID route constraints' do
    let(:non_v4_uuid) { '01936f2a-1b2c-7d3e-8f4a-5b6c7d8e9f01' }
    let(:malformed_ids) do
      [
        '123',
        '550e8400-e29b-41d4-a716-44665544000',
        '550e8400-e29b-41d4-a716-44665544000g',
        '550e8400-e29b-41d4-a716-446655440000-extra',
        '550E8400-E29B-41D4-A716-446655440000'
      ]
    end

    it 'accepts non-v4 lowercase UUIDs for show and reveal' do
      Bin.create(id: non_v4_uuid, payload: 'Hello, v7!')

      get "/bins/#{non_v4_uuid}"
      expect(last_response.status).to eq(200)
      expect(last_response.body).to include(non_v4_uuid)

      patch "/bins/#{non_v4_uuid}/reveal"
      expect(last_response.status).to eq(200)
      expect(JSON.parse(last_response.body)).to include('payload' => 'Hello, v7!')
    end

    it 'returns 404 without querying Bin for malformed IDs on show' do
      expect(Bin).not_to receive(:[])

      malformed_ids.each do |invalid_id|
        get "/bins/#{invalid_id}"
        expect(last_response.status).to eq(404)
        expect(last_response.body).to include('This entry was not found. Maybe the retention time has already expired')
      end
    end

    it 'returns 404 without querying Bin for malformed IDs on reveal' do
      expect(Bin).not_to receive(:[])

      malformed_ids.each do |invalid_id|
        patch "/bins/#{invalid_id}/reveal"
        expect(last_response.status).to eq(404)
      end
    end
  end

  it 'cleans up expired bins' do
    Bin.create(payload: 'Hello, World!', expire_date: Time.now.utc - 1)
    expect(Bin.count).to eq(1)
    # manually call rufus cleanup function
    Bin.cleanup!
    get '/'
    expect(Bin.count).to eq(0)
  end

  it 'does not allow saving forbidden bin params' do
    post '/', bin: { payload: 'forbidden_expire_date', expire_date: Time.now - 1 }
    expect(last_response.status).to eq(200)
    new_bin = Bin.last
    expect(new_bin.payload).to eq('forbidden_expire_date')
    # validate that it didn't save the expire_date of the past
    expect(new_bin.expire_date).to be > Time.now
  end

  it 'reveal route returns information about extra password protection' do
    bin = Bin.create(payload: 'Hello World', has_password: true)
    patch "/bins/#{bin.id}/reveal"
    expect(last_response.status).to eq(200)
    expect(JSON.parse(last_response.body)).to include('payload' => 'Hello World', 'has_password' => true)
  end
end
