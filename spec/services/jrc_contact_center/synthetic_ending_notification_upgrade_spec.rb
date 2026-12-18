# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('script/jrc_call_center_ending_notification_upgrade')

RSpec.describe JrcContactCenter::SyntheticEndingNotificationUpgrade do
  it 'refuses preparation before creating an account outside its exact disposable upgrade database' do
    expect(Account).not_to receive(:create!)
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect { described_class.new.prepare }.to raise_error(RuntimeError, /Exclusive committed notification upgrade/)
    end
  end

  it 'refuses verification before reading an old snapshot outside the authorized environment' do
    expect(File).not_to receive(:read).with(described_class::BEFORE)
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect { described_class.new.verify }.to raise_error(RuntimeError, /Exclusive committed notification upgrade/)
    end
  end

  it 'keeps the earlier native populated upgrade and output paths independent' do
    prior = JrcContactCenter::SyntheticTypedDestinationUpgrade
    expect(described_class::DATABASE).not_to eq(prior::DATABASE)
    expect(described_class::BEFORE).not_to eq(prior::BEFORE)
    expect(described_class::AFTER).not_to eq(prior::AFTER)
    expect(described_class::HISTORY).to eq('jrc_contact_center_ending_notification_deliveries')
  end
end
