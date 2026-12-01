require 'minitest/autorun'
require 'json'
require 'digest'

module JrcBroker; end

require_relative '../../app/services/jrc_broker/legacy_timeline_binding'
require_relative '../../app/services/jrc_broker/origin_snapshot'

class LegacyTimelineBindingTest < Minitest::Test
  def config
    {
      'account_id' => 1, 'current_inbox_id' => 5, 'legacy_inbox_id' => 8,
      'legacy_channel_id' => 9, 'legacy_channel_type' => 'Channel::Api', 'legacy_channel_updated_at' => '2026-11-26T11:00:00.000000Z',
      'integration_id' => 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'instance_id' => 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'identity_revision' => 2, 'number_sha256' => Digest::SHA256.hexdigest('+15555550100'),
      'valid_from' => '2026-01-01T00:00:00Z', 'cutover_at' => '2026-11-29T00:00:00Z'
    }
  end

  def lookup(rows, account: 1, inbox: 5)
    JrcBroker::LegacyTimelineBinding.lookup(JSON.generate(rows), account_id: account, inbox_id: inbox)
  end

  def test_only_reads_explicit_account_and_target_configuration
    assert_equal 8, lookup([config]).legacy_inbox_id
    assert_nil lookup([config], account: 2)
    assert_nil lookup([config], inbox: 6)
  end

  def test_ambiguous_reversed_self_and_noncanonical_ranges_fail_closed
    assert_nil lookup([config, config])
    assert_nil lookup([config.merge('legacy_inbox_id' => 5)])
    assert_nil lookup([config.merge('valid_from' => '2026-12-01T00:00:00Z')])
    assert_nil lookup([config.merge('cutover_at' => '2026-11-29')])
    assert_nil JrcBroker::LegacyTimelineBinding.lookup('not JSON', account_id: 1, inbox_id: 5)
  end

  def test_current_instance_revision_and_number_are_fenced
    health = { 'integrationId' => config['integration_id'], 'instanceId' => config['instance_id'], 'inboxId' => 5, 'identityRevision' => 2,
               'identityApproved' => true, 'identityStatus' => 'CONFIRMED', 'checkedAt' => Time.now.utc.iso8601, 'phoneNumber' => '+15555550100' }
    identity = Struct.new(:integration_id, :instance_id, :inbox_id, :connection_state, keyword_init: true).new(
      integration_id: config['integration_id'], instance_id: config['instance_id'], inbox_id: 5,
      connection_state: { 'origin' => health.dup, 'health' => health.dup }
    )
    proof = lookup([config])
    assert proof.matches_current?(identity)
    identity.connection_state['origin']['checkedAt'] = (Time.now - 1800).utc.iso8601
    refute proof.matches_current?(identity)
    identity.connection_state['origin']['checkedAt'] = Time.now.utc.iso8601
    identity.connection_state['health']['identityRevision'] = 3
    refute proof.matches_current?(identity)
    identity.connection_state['health']['identityRevision'] = 2
    identity.connection_state['origin']['identityRevision'] = 3
    refute proof.matches_current?(identity)
    identity.connection_state['origin']['identityRevision'] = 2
    identity.connection_state['origin']['suspended'] = true
    refute proof.matches_current?(identity)
    identity.connection_state['origin'].delete('suspended')
    identity.connection_state['origin']['phoneNumber'] = '+15555550101'
    refute proof.matches_current?(identity)
  end
end
