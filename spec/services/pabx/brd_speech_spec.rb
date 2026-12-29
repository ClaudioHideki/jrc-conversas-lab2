# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdSpeech do
  let(:sender) { described_class.new(origin: 'lab', actor: 4, unit: 9, scope: {}) }
  let(:other) { described_class.new(origin: 'lab', actor: 4, unit: 10, scope: {}) }

  it 'only accepts a generated reference in its own authenticated context' do
    ticket = sender.issue('data' => { 'arquive' => 'test_123.mp3', 'audio' => 'https://invalid.example.test/never' })
    expect(sender.resolve('arquive' => ticket)['arquive']).to eq('test_123.mp3')
    expect { other.resolve('arquive' => ticket) }.to raise_error(Pabx::Error)
    expect { sender.resolve('arquive' => 'test_123.mp3') }.to raise_error(Pabx::Error)
    expect { sender.issue('data' => { 'arquive' => '../sample.mp3' }) }.to raise_error(Pabx::Error)
  end
end
