# frozen_string_literal: true

# These eight public journeys do not install any recording or quality simulator.
require 'webmock'
WebMock.enable!
WebMock.disable_net_connect!(allow_localhost: true)
root = File.realpath(ENV.fetch('GITHUB_WORKSPACE'))
owned = ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
        ENV['GITHUB_REPOSITORY'] == 'ClaudioHideki/jrc-conversas-lab2' && ENV['GITHUB_REPOSITORY_ID'] == '1402004925' &&
        ENV['GITHUB_REF_NAME'] == 'codex/control-desk-visual-browser-ci-20261217' &&
        ENV['GITHUB_RUN_ATTEMPT'] == '1' && ENV['GITHUB_EVENT_NAME'] == 'workflow_dispatch' &&
        ENV['RAILS_ENV'] == 'test' && ENV['JRC_CC_VISUAL_JOURNEYS'] == 'true' &&
        ENV['JRC_QA_NOTIFICATION_HISTORY_SEED'] == '0' && ENV.fetch('GITHUB_SHA') == ENV.fetch('SOURCE_SHA') &&
        !ENV['DATABASE_URL'] && !ENV['GH_TOKEN'] && !ENV['SUPABASE_URL'] && !ENV['SUPABASE_SERVICE_ROLE_KEY']
raise 'Exclusive isolated visual server required' unless owned

require File.join(root, 'config/environment')
require File.join(root, 'spec/integration/jrc_contact_center/owned_public_ending_queue')
SyntheticPublicEndingQueue.install!
raise 'Unexpected recording source configured' if TelephonyIntegration.exists?
run Rails.application
