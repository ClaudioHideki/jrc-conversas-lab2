require 'rails_helper'

RSpec.describe Pabx::BrdCommand do
  let(:plan) { { 'resource' => 'audio', 'kind' => 'aud', 'fields' => { 'alias' => 'Welcome' } } }
  let(:bytes) { "RIFF\x00\xed".b }
  let(:media) { { 'sha256' => Digest::SHA256.hexdigest(bytes), 'mime' => 'audio/wav' } }

  it 'uses fixed destinations and disallows unassigned numbers and paths' do
    { 'extensions' => 'admin/ramais', 'ivr' => 'admin/uras', 'queues' => 'admin/filas', 'hours' => 'admin/expediente' }.each do |key, path|
      create_command = described_class.new({ 'resource' => key, 'external_id' => nil })
      update_command = described_class.new({ 'resource' => key, 'external_id' => '23' })
      expect([create_command.verb, create_command.path]).to eq([:post, "/api/v1/#{path}/store"])
      expect([update_command.verb, update_command.path]).to eq([:put, "/api/v1/#{path}/update/23"])
    end
    expect { described_class.new(plan.merge('external_id' => '../12')) }.to raise_error(Pabx::Error)
    expect { described_class.new(plan.merge('resource' => 'numbers')) }.to raise_error(Pabx::Error)
  end

  it 'encodes the inspected audio once with a generated filename and an intact binary body' do
    headers = {}
    command = described_class.new(plan.merge('media' => media), bytes: bytes)
    expect(command.path).to eq('/api/v1/admin/audios/store-audio')
    body = command.encode(headers)
    expect(headers['Content-Type']).to start_with('multipart/form-data; boundary=')
    expect(body).to include('name="alias"', 'name="file"; filename="audio.wav"', "audio/wav\r\n\r\n".b + bytes)
    expect(command.inspect).not_to include('Welcome')
    waiting = plan.merge('kind' => 'moh', 'media' => media)
    expect(described_class.new(waiting).path).to eq('/api/v1/admin/audios/store-musica-espera')
    expect { described_class.new(waiting, bytes: bytes + 'x').encode({}) }.to raise_error(Pabx::Error)
  end

  it 'does not use an alias as proof of an uploaded file' do
    expect(Pabx::BrdPublicationProbe.new(nil, nil, plan).after(nil)).to be_nil
  end

  it 'never retries a write or refreshes a failed bearer in the verified session' do
    integration = create(:telephony_integration, pabx_username: 'synthetic', pabx_password: SecureRandom.hex,
                         pabx_settings: { 'enabled' => true, 'expected_tenant' => '41', 'base_url' => 'https://synthetic.example.test' })
    client = Pabx::Client.new(integration)
    command = described_class.new(plan.merge('external_id' => '4'))
    expect { client.deliver(command) }.to raise_error(Pabx::Error, 'FORBIDDEN')
    expect(client).to receive(:exchange).with(:post, '/api/v1/auth/login', anything).once
                                       .and_return(status: 200, body: { token: SecureRandom.hex }.to_json)
    expect(client).to receive(:exchange).with(:put, '/api/v1/admin/audios/update-audio/4', command, token: anything).once
                                       .and_return(status: 401)
    client.with_publication_session do
      expect { client.deliver(command) }.to raise_error(Pabx::Error, 'INVALID_CREDENTIALS')
      expect { client.deliver(command) }.to raise_error(Pabx::Error, 'FORBIDDEN')
    end
  end
end
