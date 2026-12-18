require 'rails_helper'

RSpec.describe JrcAi::SpeechSynthesis::Request do
  let(:configuration) do
    instance_double(JrcAi::SpeechSynthesis::Configuration, model: 'gpt-4o-mini-tts', voices: %w[alloy nova], instructions?: true)
  end
  let(:request) { described_class.new(configuration: configuration) }
  let(:valid) { { 'text' => 'SYNTHETIC Olá, aguarde o atendimento.', 'voice' => 'alloy', 'speed' => 1.0 } }

  it 'preserves exact text and only supported explicit voice, speed and intonation' do
    result = request.call(valid.merge('instructions' => 'Fale em português, com tom acolhedor.'))
    expect(result).to eq(model: 'gpt-4o-mini-tts', input: valid.fetch('text'), voice: 'alloy', speed: 1.0,
                         response_format: 'wav', instructions: 'Fale em português, com tom acolhedor.')
  end

  it 'does not add a language, style, model override or invented default' do
    expect(request.call(valid)).to eq(model: 'gpt-4o-mini-tts', input: valid.fetch('text'), voice: 'alloy', speed: 1.0, response_format: 'wav')
  end

  it 'refuses instructions when the explicitly selected legacy model does not support them' do
    allow(configuration).to receive(:instructions?).and_return(false)
    expect { request.call(valid.merge('instructions' => 'SYNTHETIC unsupported style')) }.to raise_error(JrcAi::SpeechSynthesis::Error)
  end

  [
    nil, false, [], {}, { 'account_id' => '22' }, { 'model' => 'wrong-endpoint-model' },
    { 'speed' => '1' }, { 'text' => 'x' * 4097 }, { 'text' => "invalid\u0000text" }, { 'text' => '' },
    { 'voice' => 'unknown-voice' }, { 'speed' => Float::NAN }, { 'speed' => 0.2 }, { 'speed' => 4.1 },
    { 'instructions' => "invalid\u0000style" }
  ].each_with_index do |changes, index|
    it "refuses invalid, unscoped or unsupported synthesis input #{index}" do
      input = changes.is_a?(Hash) && changes.any? ? valid.merge(changes) : changes
      expect { request.call(input) }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_input_invalid) }
    end
  end
end
