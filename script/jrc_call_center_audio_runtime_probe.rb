# frozen_string_literal: true

require 'json'
require 'digest'
require 'tempfile'

# Direct stdlib execution of the production bounded process and argument builders.
# This is a base/runtime dependency probe, not a Rails or product-image smoke test.
module JrcContactCenter; end

%w[audio_probe_process audio_media_decoder audio_media_probe].each do |name|
  require_relative "../app/services/jrc_contact_center/#{name}"
end

module ControlDeskAudioRuntimeProbe
  SOURCES = %w[audio_probe_process audio_media_decoder audio_media_probe].freeze

  def self.validate_environment!
    valid = ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            ENV.fetch('GITHUB_SHA', '').match?(/\A[0-9a-f]{40}\z/) && RUBY_VERSION == '3.4.12' &&
            RUBY_PLATFORM.include?('linux-musl') && File.read('/etc/alpine-release').start_with?('3.24.')
    raise 'Only the approved isolated Alpine runtime is allowed' unless valid
  end

  def self.run(arguments, file: nil)
    result = JrcContactCenter::AudioProbeProcess.new.call(arguments: arguments, file: file)
    raise "Bounded media process did not complete: #{result.state}" unless result.state == :ok

    result.output
  end

  def self.tools
    %w[ffmpeg ffprobe].to_h do |name|
      binary = "/usr/bin/#{name}"
      version = run([binary, '-version']).lines.first.to_s.strip[0, 200]
      raise "Actual #{name} version required" unless version.start_with?("#{name} version ")
      raise "Actual #{name} fd input required" unless run([binary, '-protocols']).split('Output:').first.lines.map(&:strip).include?('fd')

      [name, version]
    end
  end

  def self.probe(file, pcm)
    reader = JrcContactCenter::AudioMediaProbe.new
    decoder = JrcContactCenter::AudioMediaDecoder.new
    metadata = JSON.parse(run(reader.send(:arguments), file: file))
    streams = metadata.fetch('streams')
    valid = metadata.dig('format', 'format_name') == 'wav' && streams.length == 1 &&
            streams.first.slice('codec_name', 'codec_type', 'sample_rate', 'channels') ==
              { 'codec_name' => 'pcm_s16le', 'codec_type' => 'audio', 'sample_rate' => '8000', 'channels' => 1 }
    raise 'Actual source metadata differs from the owned WAV' unless valid
    raise 'Actual owned WAV duration required' unless Float(metadata.fetch('format').fetch('duration')).between?(0.99, 1.01)

    expected = Digest::SHA256.hexdigest(pcm)
    raise 'Production decoder did not reproduce the exact PCM' unless run(decoder.send(:arguments), file: file) == "SHA256=#{expected}\n"

    { format: 'wav', samples: 8000, sample_rate: 8000, channels: 1, decoded_pcm_sha256: expected }
  end

  def self.with_owned_wav
    pcm = ([0, 1000, -1000, 0] * 2000).pack('s<*')
    wave = 'RIFF'.b + [pcm.bytesize + 36].pack('V') + 'WAVEfmt '.b + [16, 1, 1, 8000, 16_000, 2, 16].pack('VvvVVvv') +
           'data'.b + [pcm.bytesize].pack('V') + pcm
    Tempfile.create(['jrc-control-desk-runtime-', '.wav']) do |file|
      file.binmode
      file.write(wave)
      file.flush
      yield file, pcm
    end
  end

  def self.call
    validate_environment!
    versions = tools
    warn JSON.generate(actual_bounded_media_tools: versions)
    result = with_owned_wav { |file, pcm| probe(file, pcm) }
    hashes = SOURCES.to_h do |name|
      path = File.expand_path("../app/services/jrc_contact_center/#{name}.rb", __dir__)
      [name, Digest::SHA256.file(path).hexdigest]
    end
    { source_sha: ENV.fetch('GITHUB_SHA'), base_image: ENV.fetch('JRC_AUDIO_RUNTIME_BASE'),
      alpine: File.read('/etc/alpine-release').strip, ruby: RUBY_VERSION, architecture: RUBY_PLATFORM,
      package: ENV.fetch('JRC_AUDIO_PACKAGE'), tools: versions, production_source_sha256: hashes, decoded: result,
      both_fd_inputs_verified: true, production_process_limits_preserved: true, product_image_built_or_tested: false }
  end
end

puts JSON.generate(ControlDeskAudioRuntimeProbe.call) if $PROGRAM_NAME == __FILE__
