"""One archived linux/amd64 release candidate, a single previously unused LAB2 homologation tag."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import traceback
from urllib import error, parse, request

REPO = 'ClaudioHideki/jrc-conversas-lab2'
API = 'https://api.github.com/repos/' + REPO
BRANCH = 'codex/control-desk-agentes-ghcr-8a7ef044'
SOURCE = '8a7ef0447249b83e42f4047aeb838e361e3b70d8'
BUILD = '83c400e082994eae7794e9e9699f99e517bc2869'
BUILD_RUN = 52205287642
CHECK = '3baa242ceab7100d96deb80e35f504de9b4d171c'
CHECK_RUN = 50299097594
PACKAGE = REPO.lower()
REGISTRY = 'https://ghcr.io/v2/' + PACKAGE + '/'
NAME = 'ghcr.io/' + PACKAGE
TAG = 'hml-control-desk-8a7ef044-20261228-52205287642'
HML = NAME + ':' + TAG
SAVED = NAME + ':sha-' + SOURCE
ID = 'sha256:8635c4efdff91a4e3354b6b9d242ffd4bb93058627fe49ad3f65b211dc85e36a'
LEGACY_TAG = 'sha-0da15be236ba43fcfc01ec0f65877321bcf0a38d'
LEGACY = 'sha256:8f7bc5df140f57106a2fdcffcab212bda5e9b3068d19a8190aed9b89481b4ed8'
LEGACY_CONFIG = 'sha256:bd3180f5372b490be273598f74cf2dafb6f2760b087140cf7c2782158d227a9c'
EARLIER_TAG = 'hml-control-desk-9bda3acb-20261218-50291092065'
EARLIER = 'sha256:5a04f8e9ec58667ef44f33de6c22073a7ffddc0ded075912cee1870478318902'
EARLIER_CONFIG = 'sha256:1cda637ce8d0559e99213bb90ce8efd15f1dfd769a18b3d534b725d174f6cc87'
INTERMEDIATE_TAG = 'hml-control-desk-b433ac32-20261218-50324848157'
INTERMEDIATE = 'sha256:2804e8b0d4e24e64e3068fa3ac4a9e7929737097ea01b036bb0581e569d805b7'
INTERMEDIATE_CONFIG = 'sha256:ce6b8f7c05b8908f545d7e12d6b7d530407b1d0e723242de6b23060bc5775aaf'
PRIOR_TAG = 'hml-control-desk-5dea05d1-20261219-50374139439'
PRIOR = 'sha256:82484024b14e653042e4fe8b5ece75597414d29cf184b778d3e5a51719eee0a1'
PRIOR_CONFIG = 'sha256:ecf4cc6a2d25c5fe2d2c638a1d41b535f962306405636e82d280f7cd61b42043'
FIGURE_TAG = 'hml-control-desk-f4bbc75d-20261219-50480939415'
FIGURE = 'sha256:dd69c03ee3f07b76eab6f1d56cb1f05d04ed29fd0b6897708e607517c84063a9'
FIGURE_CONFIG = 'sha256:541602ef16a7a7b26623c098542a96d49a69d14326d0aa54a9b44ac108433e07'
LAYOUT_TAG = 'hml-control-desk-7dd3fe12-20261219-50522418589'
LAYOUT = 'sha256:d93f6976189a7e13f26dc98c0dd327677a3c3ac6113fb55c3b84d04c56e22d02'
LAYOUT_CONFIG = 'sha256:ab2c4ab50a1bffd23c181ed5efa21b7bbc703fa0435aa59a94611efda1ab61e9'
SYNC_TAG = 'hml-control-desk-31b52c7f-20261223-51332139797'
SYNC = 'sha256:feffc47ffcfca5a4a456eb2921dfe327fd10ed99a40af9f30ffa1d85a903bdc1'
SYNC_CONFIG = 'sha256:9711f689adbd5fe3c37bcd541055d73c5bddc9fd1cae379c31197323fde973e6'
BIDIR_TAG = 'hml-control-desk-19d51eed-20261223-51390351476'
BIDIR = 'sha256:6dc060d450b28e102dcdb291f1a84be43482b1843a487dc7d7b5465de186261c'
BIDIR_CONFIG = 'sha256:06ff8f9f46beaa25fe45ac2581af7d3c5973241811e51503a1b5342826d618d8'
OLD_TAG = 'hml-control-desk-69c67f50-20261223-51454712287'
OLD = 'sha256:822f89d54319098814b36e3ea61865a22abe7048a31f87ec1d71df05a7a47731'
OLD_CONFIG = 'sha256:bfb382f9768cc9bf193f6c02691fbec9948ffdccfe0bbdeddade90f3a19b147e'
BASELINE = '5dea05d1962b5e4d0af927c519d014229a95a410'
PRODUCTION = 'b433ac32f145f56575abd5f232d0f0c53bfcbff8'
BASE_SOURCE = '9bda3acb50a25ced057ef87a7016ceb354dc55d0'
PREVIOUS_PROMOTION = 'codex/control-desk-hml-ghcr-20261218'
TAGS_HASH = 'f82d9658f5ea3e9479e8f627532c7c57d9d19e2f0778a477059e9b04b06e7fff'
MANIFEST_ID = 955963567
MANIFEST_SHA = '04862e7375b3d62f7cdf8c06ba8fe0c19717d15d7c77b54ed3291d55c4f0871a'
ARCHIVE_SHA = '6d30721409a76c038a2e4f348e66992527232b3ac31eb1e85900eb761079c40d'
ACCEPT = ', '.join(('application/vnd.docker.distribution.manifest.v2+json',
                   'application/vnd.docker.distribution.manifest.list.v2+json',
                   'application/vnd.oci.image.manifest.v1+json', 'application/vnd.oci.image.index.v1+json'))
env = os.environ
TEMP = Path(env['RUNNER_TEMP'])
ARCHIVE = TEMP / 'validated-image.tar.gz'
DIGEST = re.compile(r'sha256:[a-f0-9]{64}')
clean_env = {k: v for k, v in env.items() if k not in ('GH_TOKEN','GITHUB_TOKEN','GHCR_TOKEN')}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def run(*args, data=None):
    return subprocess.check_output(args, input=data, stderr=subprocess.PIPE, env=clean_env).decode().strip()

class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self,*args):
        return None

opener = request.build_opener(NoRedirect)
def github(path, binary=False):
    assert path.startswith('/') and '..' not in path
    headers = {'Authorization': 'Bearer ' + env['GH_TOKEN'], 'Cache-Control':'no-cache',
               'Accept': 'application/octet-stream' if binary else 'application/vnd.github+json'}
    try:
        result = opener.open(request.Request(API + path, headers=headers), timeout=90)
    except error.HTTPError as ex:
        assert binary and ex.code == 302
        location = ex.headers['Location']
        u = parse.urlsplit(location)
        assert u.scheme == 'https' and u.netloc == 'release-assets.githubusercontent.com'
        result = opener.open(location,timeout=90)
    if binary:
        return result
    with result:
        return json.load(result)

def authorize():
    assert env['GITHUB_REPOSITORY'] == REPO and env['GITHUB_REPOSITORY_ID'] == '1402004925'
    assert env['GITHUB_ACTIONS'] == 'true' and env['RUNNER_ENVIRONMENT'] == 'github-hosted'
    assert env['GITHUB_EVENT_NAME'] == 'workflow_dispatch' and env['GITHUB_RUN_ATTEMPT'] == '1'
    assert env['GITHUB_REF'] == 'refs/heads/' + BRANCH and env['GITHUB_SHA'] == env['EXPECTED_SHA']
    assert env['TARGET'] == TAG and env['SOURCE_SHA'] == SOURCE and env['RUNNER_OS'] == 'Linux'
    assert env['RUNNER_ARCH'] == 'X64' and not env.get('DOCKER_HOST') and not env.get('DOCKER_CONTEXT')
    assert run('git','rev-parse','HEAD') == SOURCE and run('git','diff','--name-only','HEAD') == ''
    assert run('git','-C','../promotion','rev-parse','HEAD') == env['EXPECTED_SHA']
    assert run('git','-C','../promotion','status','--porcelain') == ''
    assert shutil.disk_usage(TEMP).free >= 8*1024**3

def evidence():
    for branch, head in [(BRANCH,env['EXPECTED_SHA']),('codex/control-desk-visual-consolidada-20261217',BASE_SOURCE),('codex/control-desk-cards-20261218',PRODUCTION),('codex/control-desk-automatico-20261218',BASELINE),('codex/control-desk-figura11-20261219','f4bbc75dd8647b509f9e596de409662881a9a3b1'),('codex/control-desk-layout-word-f4bbc75d','7dd3fe12a637777366a0ed7d9cfdeb1e94b274e5'),('codex/control-desk-pabx-cadastros-20261223','31b52c7fa4cbea7c859d1ebb2b9f68743f3adc83'),('codex/control-desk-pabx-publicacao-20261223','19d51eedbde4fc5d5252de0745ce520c89ca6a69'),('codex/control-desk-ramais-acoes-19d51eed','69c67f50ec73bb3bbcb2672af58ebfed3b1630ef'),('codex/control-desk-agentes-69c67f50',SOURCE),('main','e372e2392fe6b936c7404b926df6b70689ac3b65'),('codex/control-desk-visual-image-ci-20261217',BUILD)]:
        assert github('/git/ref/heads/'+branch)['object']['sha'] == head
    first='68aeb59c591d54203742488e97d2d1743f5e2d46'
    files=['ROADMAP.md','TASKS.md','docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md','app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue','app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js']
    edits=['ROADMAP.md', 'TASKS.md', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/layout.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/navigationPermissions.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/routes.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb', 'app/policies/jrc_contact_center/module_policy.rb', 'docs/adr/20261218-control-desk-navegacao-administrativa.md']
    product='029628800ccb496d9eafcfc50cd766f3ff9550d5'
    matrix_commits=[["4dc74ffbbf498455847a36164cd2a6aa1bf333f5","5dea05d1962b5e4d0af927c519d014229a95a410",["ROADMAP.md","TASKS.md","app/controllers/api/v1/accounts/base_controller.rb","app/controllers/api/v1/accounts/jrc_contact_center/access_authorizations_controller.rb","app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb","app/javascript/dashboard/components-next/sidebar/Sidebar.vue","app/javascript/dashboard/helper/agentModuleAccess.js","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRolePermissions.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue","app/javascript/dashboard/routes/index.js","app/models/account_user.rb","app/models/concerns/jrc_contact_center/account_user_permissions.rb","app/policies/contact_policy.rb","app/policies/jrc_contact_center/module_policy.rb","app/policies/jrc_customers/directory_policy.rb","app/policies/jrc_relationship/module_policy.rb","app/services/conversations/inbox_visibility.rb","app/services/jrc_approvals/authorization.rb","app/services/jrc_contact_center/access_authorization.rb","app/services/jrc_contact_center/administration.rb","app/services/jrc_contact_center/desk_directory.rb","app/services/jrc_contact_center/ivr_draft_access.rb","app/services/jrc_contact_center/module_access.rb","app/services/jrc_operations/access.rb","app/services/jrc_operator/access.rb","app/services/jrc_projects/authorization.rb","app/services/jrc_service_desk/operational_context.rb","app/services/pabx/access.rb","app/services/search_service.rb","app/views/api/v1/models/_user.json.jbuilder","db/migrate/20261219090000_add_jrc_module_limits_to_account_users.rb","db/schema.rb","docs/adr/20261219-control-desk-consulta-administrativa.md","docs/adr/20261219-control-desk-matriz-de-acesso.md","spec/requests/api/v1/accounts/jrc_contact_center/agent_module_access_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/desk_read_spec.rb"]],["896ca73af8dde782b80c159c5ff792072b852f6d","4dc74ffbbf498455847a36164cd2a6aa1bf333f5",["app/controllers/api/v1/accounts/base_controller.rb","app/javascript/dashboard/helper/agentModuleAccess.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue","app/javascript/dashboard/routes/index.js","app/services/jrc_contact_center/module_access.rb","spec/requests/api/v1/accounts/jrc_contact_center/agent_module_access_spec.rb"]],["f4bbc75dd8647b509f9e596de409662881a9a3b1","896ca73af8dde782b80c159c5ff792072b852f6d",["app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue"]]]
    layout_commits=[["5cf64c321a3459b0ba939a5c55a77df9c46a953f","f4bbc75dd8647b509f9e596de409662881a9a3b1",["TASKS.md","app/javascript/dashboard/components-next/layout/JrcTopBar.vue","app/javascript/dashboard/components-next/sidebar/Sidebar.vue","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AcwRulesEditor.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationPendingAlerts.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioAssetLibrary.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioFolderLibrary.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioSynthesisDraft.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ConfigurationAuditPage.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ControlDeskSummary.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/EndingAutomationEditor.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseCatalogEditor.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseOperationalWorkspace.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QualityReviewDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecentConfigurationActivity.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingDetailsDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueueLinksPanel.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/controlDeskView.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxNativePage.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/RecordingsPage.vue"]],["7dd3fe12a637777366a0ed7d9cfdeb1e94b274e5","5cf64c321a3459b0ba939a5c55a77df9c46a953f",["TASKS.md","app/javascript/dashboard/components-next/layout/JrcTopBar.vue","app/javascript/dashboard/components-next/sidebar/Sidebar.vue","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ControlDeskSummary.vue","tests/playwright/tests/e2e/ui/call-center-native.spec.ts"]]]
    sync_commits=[["023fdafd65b589dc370a577404c5f55f563eb35e","7dd3fe12a637777366a0ed7d9cfdeb1e94b274e5",["ROADMAP.md","TASKS.md","app/controllers/api/v1/accounts/jrc_contact_center/ivr_drafts_controller.rb","app/javascript/dashboard/api/jrcContactCenter.js","app/javascript/dashboard/i18n/locale/en/calls.json","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/i18n/locale/pt_BR/calls.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrDraftEditor.vue","app/javascript/dashboard/routes/dashboard/jrcFlows/FlowsWorkspace.vue","app/javascript/dashboard/routes/dashboard/jrcFlows/NativeFlowModule.vue","app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/FlowsWorkspace.spec.js","app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/UnifiedFlow.spec.js","app/javascript/dashboard/routes/dashboard/jrcFlows/nativeEditorBuild.js","app/javascript/dashboard/routes/dashboard/jrcFlows/workspace.en.json","app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.vue","app/services/jrc_contact_center/brd_flow_plan.rb","app/services/jrc_contact_center/ivr_queue_dispatch.rb","app/services/pabx/brd_inventory.rb","config/routes/jrc_contact_center.rb","docs/adr/20261222-control-desk-brd.md","public/jrc-flow-editor/EDITOR-BUILD-MANIFEST.json","public/jrc-flow-editor/THIRD_PARTY_NOTICES.txt","public/jrc-flow-editor/editor.css","public/jrc-flow-editor/editor.js","public/jrc-flow-editor/editor.js.LEGAL.txt","script/brd_flow_lab.rb","spec/requests/api/v1/accounts/jrc_contact_center/ivr_drafts_spec.rb"]],["bcc1f50ee92a7182ea07ee862da067043fb568f5","023fdafd65b589dc370a577404c5f55f563eb35e",["ROADMAP.md","TASKS.md","app/controllers/api/v1/accounts/jrc_contact_center/pabx_catalog_controller.rb","app/javascript/dashboard/api/jrcContactCenter.js","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxCatalog.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxCatalog.vue","app/services/jrc_contact_center/pabx_catalog.rb","app/services/pabx/brd_catalog.rb","app/services/pabx/brd_inventory.rb","app/services/pabx/client.rb","config/routes/jrc_contact_center.rb","docs/adr/20261223-control-desk-pabx-catalog.md","spec/requests/api/v1/accounts/jrc_contact_center/pabx_catalog_spec.rb"]],["309b5a71222c11eedaaa4802e94ec45912f9d602","bcc1f50ee92a7182ea07ee862da067043fb568f5",["app/javascript/dashboard/api/jrcContactCenter.js"]],["31b52c7fa4cbea7c859d1ebb2b9f68743f3adc83","309b5a71222c11eedaaa4802e94ec45912f9d602",["ROADMAP.md","TASKS.md","app/controllers/api/v1/accounts/jrc_contact_center/pabx_catalog_controller.rb","app/javascript/dashboard/api/jrcContactCenter.js","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxCatalog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxResourceSync.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxResourceSync.vue","app/models/jrc_contact_center/pabx_entry.rb","app/services/jrc_contact_center/configuration_audit_snapshot.rb","app/services/jrc_contact_center/pabx_catalog_sync.rb","app/services/pabx/brd_catalog.rb","app/services/pabx/brd_details.rb","app/services/pabx/brd_inventory.rb","config/routes/jrc_contact_center.rb","db/migrate/20261223120000_create_jrc_contact_center_pabx_entries.rb","db/schema.rb","docs/adr/20261223-pabx-unit-sync.md","spec/requests/api/v1/accounts/jrc_contact_center/pabx_catalog_sync_spec.rb"]]]
    bidirectional_commits=[["4344e71253825a538968c6ec4ce9bda86f07059b","31b52c7fa4cbea7c859d1ebb2b9f68743f3adc83",["ROADMAP.md","TASKS.md","app/controllers/api/v1/accounts/jrc_contact_center/pabx_publications_controller.rb","app/javascript/dashboard/api/jrcContactCenter.js","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublicationFields.vue","app/models/jrc_contact_center/pabx_publication.rb","app/services/jrc_contact_center/configuration_audit_snapshot.rb","app/services/jrc_contact_center/pabx_publication_options.rb","app/services/jrc_contact_center/pabx_publication_plan.rb","app/services/jrc_contact_center/pabx_publication_scope.rb","app/services/jrc_contact_center/pabx_publisher.rb","app/services/pabx/brd_catalog.rb","app/services/pabx/brd_command.rb","app/services/pabx/brd_inventory.rb","app/services/pabx/brd_publication_probe.rb","app/services/pabx/client.rb","config/routes/jrc_contact_center.rb","db/migrate/20261223140000_create_jrc_contact_center_pabx_publications.rb","db/schema.rb","docs/adr/20261223-pabx-publication.md","spec/requests/api/v1/accounts/jrc_contact_center/pabx_publications_spec.rb","spec/services/pabx/brd_command_spec.rb"]],["19d51eedbde4fc5d5252de0745ce520c89ca6a69","4344e71253825a538968c6ec4ce9bda86f07059b",["app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublicationFields.vue","db/schema.rb"]]]
    extension_commits=[["d132c7915152a8c8d1f4b575897446e3dae4bb86","19d51eedbde4fc5d5252de0745ce520c89ca6a69",["app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb","app/controllers/api/v1/accounts/jrc_contact_center/pabx_publications_controller.rb","app/javascript/dashboard/api/jrcContactCenter.js","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.vue","app/models/jrc_contact_center/pabx_publication.rb","app/services/jrc_contact_center/pabx_publication_options.rb","app/services/jrc_contact_center/pabx_publisher.rb","app/services/pabx/brd_command.rb","app/services/pabx/brd_publication_probe.rb","config/routes/jrc_contact_center.rb","spec/requests/api/v1/accounts/jrc_contact_center/pabx_publications_spec.rb"]],["0d7ea2c1d6f1521f5cf0baef19af5f594eb8dfe8","d132c7915152a8c8d1f4b575897446e3dae4bb86",["app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.vue"]],["69c67f50ec73bb3bbcb2672af58ebfed3b1630ef","0d7ea2c1d6f1521f5cf0baef19af5f594eb8dfe8",["app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDesk.vue"]]]
    staff_commits=[["4621384eeae259c7e1ef5439f6a65037c14031fd","69c67f50ec73bb3bbcb2672af58ebfed3b1630ef",["app/controllers/api/v1/accounts/jrc_contact_center/agent_profiles_controller.rb","app/javascript/dashboard/api/jrcContactCenter.js","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/DeskMetrics.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NumberDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QueueDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue","app/models/jrc_contact_center/agent_profile.rb","app/services/jrc_contact_center/administration.rb","app/services/jrc_contact_center/agent_directory.rb","app/services/jrc_contact_center/configuration_audit_snapshot.rb","app/services/jrc_contact_center/pabx_catalog_sync.rb","app/services/jrc_contact_center/pabx_publication_options.rb","app/services/jrc_contact_center/pabx_publication_plan.rb","app/services/pabx/brd_details.rb","config/routes/jrc_contact_center.rb","db/migrate/20261224183000_create_jrc_contact_center_agent_profiles.rb","db/schema.rb","spec/requests/api/v1/accounts/jrc_contact_center/agent_profiles_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/pabx_publications_spec.rb"]],["8a7ef0447249b83e42f4047aeb838e361e3b70d8","4621384eeae259c7e1ef5439f6a65037c14031fd",["app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/DeskMetrics.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NumberDesk.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QueueDesk.vue"]]]
    for revision, parent, names in [(first,BASE_SOURCE,files),(PRODUCTION,first,files[-2:]),(product,PRODUCTION,edits),(BASELINE,product,['app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js'])]+matrix_commits+layout_commits+sync_commits+bidirectional_commits+extension_commits+staff_commits:
        change=github('/commits/'+revision)
        assert change['sha']==revision and [p['sha'] for p in change['parents']]==[parent]
        assert sorted(f['filename'] for f in change['files'])==sorted(names)
    expected_files={"TASKS.md":"aba6bb05a0f1f5d5c6021ff7b81879384f415a1c2b564f7883706ca13b65d680","app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json":"8975300a14f6cbf05efdb05a40cd14fd10d7b2fdc6ea6a67031ca2c5b26663c3","app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue":"5483acea753a1d059efaa95ccd3406ead4db102c1ad223061267ec13c0c49370","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AcwRulesEditor.vue":"dbecbb54567ffe6a334550badb0944707448b37e3a55df30da6053a489c29747","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationPendingAlerts.vue":"fbd669e5460ea3d7a382a875cce95852b1abeb6572d032ae4d7badbf8243ee5b","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue":"0ee1e3648c7f4a5ad11e5599481c8884079c93809750a22dbe93c8305cb5dfb1","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue":"1afd1a6ec36f825c0cf56696c9c6ffaffbeab167ae0e32ce83c73da11ff1a727","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioAssetLibrary.vue":"d789557b56245282e60c9b354c127551d46fec24e12a664ee93b8fec73101c70","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioFolderLibrary.vue":"c61f20876c06393a95b57bdaffbf3b8e370ad4384703a36d222ef9fd42cb662f","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioSynthesisDraft.vue":"bdf12e118d7cf4c2b8fd728849cfdd6ba9f1d24c526e0b0dbf8858b5d74b4b8f","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue":"dfaa73e00bba01c7f72489709415005f4ba5c1c9b20937cb117c4a20cf5116d1","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ConfigurationAuditPage.vue":"e1dda088f030ae9fa44163526e01c5426a5137a4f124cb499ac7ef1c528e3746","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ControlDeskSummary.vue":"e4873552ad2dce04bdcda1351454a14dc59875dbeca7b8b5016338394603fc57","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/EndingAutomationEditor.vue":"d279bc22adcda6bae8b20c70b8c5ff2e657660a017e7b64e5c6f55de53789bdf","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseCatalogEditor.vue":"b80b838addf5a2d0ac23104ac69809b84f160d7ffd6c5d674a8d15682eb52e99","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseOperationalWorkspace.vue":"6bd7db6798366aed9cff85fe07b321004ff61a2f80bf4a08e3eae5c7bdfdc204","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QualityReviewDialog.vue":"f8a7ecb954d37765cdae583dcff5bdbd2b5b3aba19db51ae3a41a6bcf161306c","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecentConfigurationActivity.vue":"ce9e64ccfb3202c75253f115b2400af0f389a257234b6722725c20e0efdcb067","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingDetailsDialog.vue":"64f095937b2f7002783de6503f2786c3aa5219b981038515fe6ca2d124d47755","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.vue":"7e8327b3897d6ca15dbfd2b99b27d7d23620659372cd6d563183f26938ab48da","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueueLinksPanel.vue":"ab62a117abd5369b96c77ec5fa110908c93575e6c4ab40ef7552b1da9a08424e","app/javascript/dashboard/routes/dashboard/jrcContactCenter/controlDeskView.js":"9eef048fb16668e44cfb3de73dc53b69962c26bc036351e756dd46b8835b5d5a","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue":"21435a5967fbad6714c56081ac7f3208f06f0fe03f8ac5a46a6ecc61840c0c52","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxNativePage.vue":"5341ae0487a9f80047de14a8e515522feb9df4639e1b29d25d1b2bd832d478b7","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/RecordingsPage.vue":"87ebe56334bcd69b1fdaae291066c7f436e1ec6db430e918c9e59132bdb785f8","tests/playwright/tests/e2e/ui/call-center-native.spec.ts":"54e146a133d0caecdf50c6bb8b4230b43e42cab9d2d597cdbaa97f818933a8bb","ROADMAP.md":"513784eb04256ba06d26adb52bba2b0bd36fc33ce0b42f12a68551c72b7cc306","app/controllers/api/v1/accounts/jrc_contact_center/ivr_drafts_controller.rb":"10738220b72221910290ccabc96e515fe89b11699dc74db9ba791d47b0f524f6","app/javascript/dashboard/api/jrcContactCenter.js":"130acb94a33e9230a1638091c9c138473002bbeb7d555f768e99218653775c4e","app/javascript/dashboard/i18n/locale/en/calls.json":"8311cfcad57987debaed1e1e57d0d4f3c0f61abff605a5d6ef04a6bf3ef42c17","app/javascript/dashboard/i18n/locale/pt_BR/calls.json":"6a00dfa373b218b81452aa0344895e21e32cbfd6d1ff70ad230d77d09406c2cd","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js":"00db9d36a0540518d6a659d1b5e35558cc1ecc1ca1d5dafcb917490ee3c98d58","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.spec.js":"5cf6b97a0e00b75b4c96e32545397ec19b78128ed936066009dabf2750504015","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.vue":"0aec3db535402f7c90cc41cbec1009ccfa5e696abae782415671243da02669ce","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrDraftEditor.vue":"d5c52e3d4b6d07452eb755922f341c6ede4c91b50b81a1a933b14b12bcbb80dd","app/javascript/dashboard/routes/dashboard/jrcFlows/FlowsWorkspace.vue":"bd610dbe2ceebc064947e51b696af153eb19c7562a9673b1719714e40723896f","app/javascript/dashboard/routes/dashboard/jrcFlows/NativeFlowModule.vue":"c85c6494e6d53165760d58268824ed7def79b8686fecdda025e8da991a453721","app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/FlowsWorkspace.spec.js":"b567da898bad56dbeccfb063d2727cd37bf30d77911483a40a9bfd7f9cd3138b","app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/UnifiedFlow.spec.js":"de4e41812e7c82774351a302bb680d2e5d27c3f7b4df8e6885e4ebe47253bd30","app/javascript/dashboard/routes/dashboard/jrcFlows/nativeEditorBuild.js":"a1c0c63f004e72af1bf2bf342386b459364f2f2ba20110253f005239f0696bab","app/javascript/dashboard/routes/dashboard/jrcFlows/workspace.en.json":"c17163b5bbb009e902c6e7e011c6769ca2c8089dc499a9c4c92ba9541bc95252","app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.vue":"eee48b83394c16fa7ece255962f8cc7da4d1ec0f73c99eb707a3923f6e97dd04","app/services/jrc_contact_center/brd_flow_plan.rb":"9ab90641486ce12eed02302c812e1c90a2d4f8f0435473f469bf0a021b165dab","app/services/jrc_contact_center/ivr_queue_dispatch.rb":"3207064907be9c794fee695134ac4d7b12d77aba629f5207b5dc13948348ad68","app/services/pabx/brd_inventory.rb":"e4a0a20722f07c547483e034a09592e5ca8a16eaab6c9464238568aa681871e2","config/routes/jrc_contact_center.rb":"33a62844c529ce978619388d79a864c95fe5c1abff40f7207a118478a17c4d81","docs/adr/20261222-control-desk-brd.md":"909da2168636aba24e05bbca2e804eba8edc25ea6d5429dc1dc73562f2aba7dc","public/jrc-flow-editor/EDITOR-BUILD-MANIFEST.json":"0b3d04a1abd08e05218fc001b63e9e8ec8b288deac2e64db8e7c28c78b2512af","public/jrc-flow-editor/THIRD_PARTY_NOTICES.txt":"455c8eb16f91453e9afafe34904d4be48f1ccaefb2441ec90f15049ad8256124","public/jrc-flow-editor/editor.css":"6d12e25fe86f1753213f908cb7c753fb200492c9f930f3214a6ae048392727fa","public/jrc-flow-editor/editor.js":"6053bbfb8b20ca51ebda02eb767cab208dea7693896cd42bc176add0639f0756","public/jrc-flow-editor/editor.js.LEGAL.txt":"168d9769bf2a0138c0a57d454766587805f337e01601f20b47471819bcbb602f","script/brd_flow_lab.rb":"05d214c22d9ef0665bfa80c84a0f1c53da1b9b490b4d6177b620a3147d40c9b5","spec/requests/api/v1/accounts/jrc_contact_center/ivr_drafts_spec.rb":"4024f1d85ac3194e1aa4423034c475c36272bc51f0009a2ebafc268858b495df","app/controllers/api/v1/accounts/jrc_contact_center/pabx_catalog_controller.rb":"8bed4dd22fe2947ec8ff986cd6bed97eb7e604d32a74f49292070b533093a65e","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxCatalog.spec.js":"8042e5380b7d30c9371034bceb3b8e52e92010337f97694f5101239d14afdf4c","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxCatalog.vue":"725563d24d0baba7889c100209805deba3f8785267b68fa855e0a2551edb7163","app/services/jrc_contact_center/pabx_catalog.rb":"07d32caa9b0cc170ff72775fb9184fe4883f984dc7ef85097edf7156fcc165e4","app/services/pabx/brd_catalog.rb":"743670195d91bfd4ccbcfc1d6d188402019fab3cb4b395850c79307c425d6a27","app/services/pabx/client.rb":"a2dcecf923d619b94a49d8b9294d4f4e46be5bc8ef59a053215ff72464e1c1b2","docs/adr/20261223-control-desk-pabx-catalog.md":"9340af10730e6f809e5017184743a54e68a206b3f12eebea9e2e085cb0da01db","spec/requests/api/v1/accounts/jrc_contact_center/pabx_catalog_spec.rb":"cea84e635f5d59ca2e6e429224450b3c4c0b9a7583c9cf9f2efc20e41c6d96ea","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxResourceSync.spec.js":"dbe44bcc011d761c1c0ec736034d0c4088992b97cedc348f11d48d2be8871439","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxResourceSync.vue":"9f7b4fa3b18933dcf391887dc64a69cb9bf4eedf02d6eeb52e916f1b13ae46ed","app/models/jrc_contact_center/pabx_entry.rb":"1c03d815906525ff383f3aad472ee885059944f075449be04cf5028e81bd6ce5","app/services/jrc_contact_center/configuration_audit_snapshot.rb":"fa068c0ca175287ea13c2158a0926c1fdaaf47b404ab4cdd4ae0cd58ac390597","app/services/jrc_contact_center/pabx_catalog_sync.rb":"c980fd7b6f32f4b60240a85bc07727a9f868670c6883f55b2fa1f159716347f5","app/services/pabx/brd_details.rb":"dced071e5d23fded49b687cea5a4c89b0c86d0d128c6755b78d399e12cda3366","db/migrate/20261223120000_create_jrc_contact_center_pabx_entries.rb":"0f3d075f19f50149680e69210884a51ad859e79ec897a0996d1a99c44c432c8d","db/schema.rb":"2e660647b6026e17de53a985e037b81fd05aa1f22730b00b703eeca05b5759ee","docs/adr/20261223-pabx-unit-sync.md":"24dd7618526848390029700e8289ade239b65642c5b58764abea3fd7becd5939","spec/requests/api/v1/accounts/jrc_contact_center/pabx_catalog_sync_spec.rb":"d598b79626ce82b3a99ba5d1fbf067cc16f858f01f8f428b6fb43bdb75c879dd","app/controllers/api/v1/accounts/jrc_contact_center/pabx_publications_controller.rb":"88bdf31639e2b1a6c764224fcf915491aa7d06b39a81064e43d03ac2fe2d9624","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.spec.js":"aae78ac1dfa582c7c3cdd53fba9ea34338cdb54a4a8481506eb695e28ded90e7","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublication.vue":"0eae1b37a5b2576b6376888da1e3c0d8536133415db2805e4db3ee789b5a0c80","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublicationFields.vue":"de097262d98b947e39f4263c2b7bf1e144462755a26c30b9c1034503498002f2","app/models/jrc_contact_center/pabx_publication.rb":"95023d718baf193a1ac5aa35bdb0200c6fa5aa5ebb1abc5947ac0e64b3617326","app/services/jrc_contact_center/pabx_publication_options.rb":"e780843b8af06797bfc0504050a75dc2960253e31f388286e246fb748773c20c","app/services/jrc_contact_center/pabx_publication_plan.rb":"601e117a264c72ebeea7aa78d79dc08512e0eafbca7835a11b53f0d58969d082","app/services/jrc_contact_center/pabx_publication_scope.rb":"34b7ff2fe16730438b46db2ff9dceffb4db75e346e78a1c89501a5ccb9a29066","app/services/jrc_contact_center/pabx_publisher.rb":"02a5c1cba84cbc13f13fec34237696b9d210153541865ca967bc7fe671d40d4f","app/services/pabx/brd_command.rb":"c4b5ea8809cf6d24f05f0802c0b4acb885e45b02334538f2e74fe43852e98902","app/services/pabx/brd_publication_probe.rb":"63cf95123ff795087c71ba953b2a76118103662eb0f48c9fd4795195970f3599","db/migrate/20261223140000_create_jrc_contact_center_pabx_publications.rb":"4e1880e31f2b267bda016d5a8d9727a1a16164d38de00fc36676eeb59d5dc538","docs/adr/20261223-pabx-publication.md":"92193a6dd4054f8290c722dd1ad7ed3ea66269823ba8cad66a56c822121edba1","spec/requests/api/v1/accounts/jrc_contact_center/pabx_publications_spec.rb":"84dd5aabf2d8b4badc449c8c2ceabbf81e2cc7fd9eee500b3a6383f518aafd07","spec/services/pabx/brd_command_spec.rb":"6bb5d215d7ff20e2d31f70193398b53ad9046b5e476fbb0cd401d58d94ae2704","app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb":"5bfe74e95c866abf0fcf1ae1c67f48ec5cc269b0bf25a88da2a7b08bdfe575ea","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDesk.vue":"0f2b685cc129ace713154c707e05bed14b0d079aea8b5196f47e6fd54bfd0103","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDialog.vue":"024a9bd43dd8d20b52082472a85efba04850d59f0abfac5c5fce4d4cdb7a8edc","app/controllers/api/v1/accounts/jrc_contact_center/agent_profiles_controller.rb":"bcaa4604ba3a66ad6019b0d5916cd761e16b96efd8665d9fe9a07fe39f8dcb59","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentDesk.vue":"70c1015e2b4dcd9fa569f9ce6fcdab820583c042ccfde7b20cd41b34a5796baa","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/DeskMetrics.vue":"1a8dc3f7e0923508c52f074b4c98653bd932a1808cc67fb490755f0148aa9e70","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NumberDesk.vue":"47d96d946984560e9cb7e3c7e8ff999b2744253cb3f36b7f69469c91bfd539c7","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QueueDesk.vue":"23272b2a1ed97a437e5aaf7698887e0b8b4216c1ab4d6f112b01f46974bfb0e4","app/models/jrc_contact_center/agent_profile.rb":"7faf8c209d481e9e0eff228cad2f89edc1d6abc1303b069918dbf0ffe5520d6c","app/services/jrc_contact_center/administration.rb":"a6524a8f97305d74e66661e483eaebd6d752f332b79cb9f95c60ceaad550f252","app/services/jrc_contact_center/agent_directory.rb":"2060520e628870bad3c1081b584e837484ad1139a0248ce68c7b769f62704430","db/migrate/20261224183000_create_jrc_contact_center_agent_profiles.rb":"4a68fbf8ab87dcb6db9788a20b96fc5a5abc4479682c6952bcacec038663eb4d","spec/requests/api/v1/accounts/jrc_contact_center/agent_profiles_spec.rb":"c8f4da64720002b0da68f7622338191b010e67f8d00a5ae6c54f1ae620712fc9","app/javascript/dashboard/components-next/sidebar/Sidebar.vue":"2bd93741113aad91a90a4eaed108f335cda88557ff9015806ea8294353cf56b4","app/javascript/dashboard/components-next/layout/JrcTopBar.vue":"e19bba52cf1b1be2fe15b167349a1d3085293045dd04011bc69863b101b3d042"}
    assert all(sha(Path(path).read_bytes())==filehash for path,filehash in expected_files.items())
    checks=[
        (52181664042,'2e25d2601828290f723082a8da6f52cb858798de','success',{'promote':'success','verify':'success'}),
        (51454712287,'1735a83e1d7974c89b3b0377fd9050a258ec728f','success',{'image_candidate':'success'}),
        (52198542779,'feacfda4057f5d13b17dbb59521078cb6b0b18c4','success',{'browser_validation':'success'}),
        (52194139663,'21db7b11bb5e4c80cfdae1fd2d13762a25637b6b','success',{'isolated_lab2':'success'}),
        (51406797192,'8add1b7cb17ece518787fb679e168866d0c9b354','success',{'promote':'success','verify':'success'}),
        (51390351476,'69adf0b73c2abcc282f2f8601b10892131668c40','success',{'image_candidate':'success'}),
        (51449253800,'96f314662aaed832f85bf058c155d75cff460ed5','success',{'browser_validation':'success'}),
        (51446987741,'7387847b01dc0e8e81e4d434b11d601dfc0d7ca6','success',{'isolated_lab2':'success'}),
        (51340634517,'160efb8b1d20b819b8c65094a56e7c447e9376e0','success',{'promote':'success','verify':'success'}),
        (51332139797,'41b37eef8b0511980e6fd13f2114cdc88de1f8df','success',{'image_candidate':'success'}),
        (51373239523,'8ccec5ff3e0fb216cc8aa40c2b6df868b3bbcf2d','success',{'browser_validation':'success'}),
        (51373189936,'fd96e69428d57957f81328d43508e55984aa2259','success',{'isolated_lab2':'success'}),
        (50527097770,'7ed5704def4c439b47681931050eea74a42e8478','success',{'promote':'success','verify':'success'}),
        (50522418589,'c239c0311e88884f706d4ecf077713fe0c2e57c1','success',{'image_candidate':'success'}),
        (51325690287,'d9a646e5413f26adbc27f7c2cd0513d38c34039d','success',{'browser_validation':'success'}),
        (51325651126,'d43aafa6be7d03cbdd62aed521a1304563150a75','success',{'isolated_lab2':'success'}),
        (50486312885,'72a2074f748be35b77189eacac1e5fdc0e47bc8a','success',{'promote':'success','verify':'success'}),
        (BUILD_RUN,BUILD,'success',{'image_candidate':'success'}),
        (50515086450,'094b884246bc0c9fb3adf6eccd753a2c798dda4a','success',{'browser_validation':'success'}),
        (50514925216,'eec952ddc04ea2e57a41304344cdaea4a9e91ff8','success',{'isolated_lab2':'success'}),
        (50470451793,'fe6056239cc7052025870c42d70ecb60c82759c2','success',{'promote':'success','verify':'success'}),
        (50339595875,'b4890a9fe781011aa3dc0b9bd53643fc537fb7e1','success',{'promote':'success','verify':'success'}),
        (50300654779,'b2e5e2cc945d9cccacbb7fe5d4b73ef949d355f4','success',{'promote':'success','verify':'success'}),
        (CHECK_RUN,CHECK,'failure',{'regression':'success','frontend':'failure'}),
        (50299513391,'f6810875e417db059b9c28913168237574315e3b','failure',{'frontend':'failure'}),
        (50299860402,'370258c838868d7458e37773444f3482a608f798','success',{'frontend':'success'}),
    ]
    for run_id,commit,status,expected in checks:
        phase='/actions/runs/'+str(run_id)
        r=github(phase)
        assert r['head_sha']==commit and r['conclusion']==status and r['run_attempt']==1
        assert r['repository']['full_name']==r['head_repository']['full_name']==REPO
        assert r['event']=='workflow_dispatch' and r['path']=='.github/workflows/teste-runner.yml'
        assert r['head_branch']=={
            52181664042:'codex/control-desk-ramais-ghcr-69c67f50',51454712287:'codex/control-desk-visual-image-ci-20261217',
            52198542779:'codex/control-desk-visual-browser-ci-20261217',52194139663:'codex/control-desk-visual-five-ci-20261218',
            51406797192:'codex/control-desk-pabx-ghcr-19d51eed-20261223-r2',51390351476:'codex/control-desk-visual-image-ci-20261217',
            51449253800:'codex/control-desk-visual-browser-ci-20261217',51446987741:'codex/control-desk-visual-five-ci-20261218',
            51340634517:'codex/control-desk-pabx-ghcr-31b52c7f-20261223',51332139797:'codex/control-desk-visual-image-ci-20261217',
            51373239523:'codex/control-desk-visual-browser-ci-20261217',51373189936:'codex/control-desk-visual-five-ci-20261218',
            50527097770:'codex/control-desk-layout-ghcr-20261219',50522418589:'codex/control-desk-visual-image-ci-20261217',
            51325690287:'codex/control-desk-visual-browser-ci-20261217',51325651126:'codex/control-desk-visual-five-ci-20261218',50486312885:'codex/control-desk-figura11-ghcr-20261219',50470451793:'codex/control-desk-automatico-ghcr-20261219',50339595875:'codex/control-desk-cards-ghcr-20261218',BUILD_RUN:'codex/control-desk-visual-image-ci-20261217',
            50515086450:'codex/control-desk-visual-browser-ci-20261217',
            50514925216:'codex/control-desk-visual-five-ci-20261218'}.get(run_id,PREVIOUS_PROMOTION)
        jobs=github(phase+'/jobs?per_page=100')['jobs']
        assert len(jobs)==len(expected) and {j['name']:j['conclusion'] for j in jobs}==expected
        for j in jobs:
            assert j['steps']
            if j['conclusion']=='success':
                optional=[('Identify the public failing test without exporting the report','skipped')] if run_id==50299860402 else []
                assert [(s['name'],s['conclusion']) for s in j['steps'] if s['conclusion']!='success']==optional
            else:
                assert j['name']=='frontend'
                assert [s['name'] for s in j['steps'] if s['conclusion']=='failure']==['WhatsApp delivery and inbox reconnect regressions']
    d=github('/releases/486916125')
    assert d['id']==486916125 and d['draft'] is True and d['published_at'] is None
    assert d['tag_name']=='control-desk-visual-storage-20261217-50139356019'
    assets={}
    for page in range(1,11):
        rows=github('/releases/486916125/assets?per_page=100&page='+str(page))
        assert isinstance(rows,list) and len(rows)<=100
        for item in rows:
            assert item['id'] not in assets
            assets[item['id']]=item
        if len(rows)<100: break
    else: raise ValueError('draft capacity reached')
    assert assets[MANIFEST_ID]['digest']=='sha256:'+MANIFEST_SHA
    with github('/releases/assets/'+str(MANIFEST_ID),True) as f:
        raw=f.read(65536)
    assert sha(raw)==MANIFEST_SHA and len(raw)==assets[MANIFEST_ID]['size']
    m=json.loads(raw)
    assert m['source_sha']==SOURCE and m['infra_sha']==BUILD and m['run']==BUILD_RUN and m['image_id']==ID
    assert m['tag']==SAVED and m['repository']==REPO and m['release_id']==d['id']
    assert m['layers']==13 and m['image_bytes']==2181026268 and m['platform']=='linux/amd64' and m['archive_sha256']==ARCHIVE_SHA and m['archive_bytes']==869735619
    assert m['smoke_passed'] and m['full_ui']==8 and m['archive_load_verified'] and m['private_recovery_verified']
    assert m['administrator_cards']==15 and m['administrator_links']==m['new_admin_links']==15 and m['agent_cards']==8 and m['registry_push'] is False
    assert m['native_run']==52194139663 and m['browser_run']==52198542779
    assert m['manifest_digest']=='sha256:924008d745dbdbb3aaa0db712fe74344950443d9427d93e300e1cca33cea9425'
    assert m['blocked_originals']==5 and m['original_passes']==0 and m['independent_public_passes']==5
    assert m['archive']=='jrc-conversas-amd64-8a7ef0447249-52205287642.tar.gz'
    assert len(m['parts'])==4 and sum(p['bytes'] for p in m['parts'])==m['archive_bytes']
    for i,p in enumerate(m['parts'],1):
        asset=assets[p['id']]
        assert asset['name']==p['name']==m['archive']+'.part%03d'%i
        assert asset['size']==p['bytes'] and asset['digest']=='sha256:'+p['sha256'] and asset['state']=='uploaded'
    return m

def download():
    m=evidence()
    assert not run('docker','image','ls','-q','--filter','reference='+NAME+':*')
    os.umask(0o077)
    whole=hashlib.sha256()
    with ARCHIVE.open('xb') as target:
        for p in m['parts']:
            part=hashlib.sha256()
            n=0
            with github('/releases/assets/'+str(p['id']),True) as f:
                for block in iter(lambda: f.read(1024**2),b''):
                    n+=len(block)
                    assert n<=p['bytes']
                    part.update(block)
                    whole.update(block)
                    target.write(block)
            assert n==p['bytes'] and part.hexdigest()==p['sha256']
    assert ARCHIVE.stat().st_size==m['archive_bytes'] and whole.hexdigest()==ARCHIVE_SHA
    print('JRC_CHECK archive verified',ARCHIVE_SHA)

def inspect(ref):
    image=json.loads(run('docker','image','inspect',ref))[0]
    assert image['Id']==ID and image['Os']=='linux' and image['Architecture']=='amd64'
    assert image['Config']['Labels']['org.opencontainers.image.revision']==SOURCE
    assert image['Config']['Labels']['io.jrc.control-desk.native-run']=='52194139663'
    assert len(image['RootFS']['Layers'])==13 and all(DIGEST.fullmatch(i) for i in image['RootFS']['Layers'])
    assert run('docker','run','--pull=never','--network','none','--read-only','--rm','--entrypoint','cat',ID,'/app/.git_sha')==SOURCE
    run('docker','run','--pull=never','--network','none','--read-only','--rm','--entrypoint','test',ID,'!','-e','/app/script/precimech_hotfix')
    return {'id':ID,'layer_hash':sha('\n'.join(image['RootFS']['Layers']).encode()),
            'layers':len(image['RootFS']['Layers']),'bytes':image['Size']}

def verify_layers():
    # Docker's local storage size may vary after export and import. Check the
    # actual byte streams against the config digest from the original smoke.
    import tarfile
    import gzip
    with tarfile.open(ARCHIVE,'r:gz') as ar:
        descriptor,=json.load(ar.extractfile('manifest.json'))
        assert descriptor['RepoTags']==[SAVED]
        config_bytes=ar.extractfile(descriptor['Config']).read()
        assert 'sha256:'+sha(config_bytes)==ID
        config=json.loads(config_bytes)
        assert config['architecture']=='amd64' and config['os']=='linux'
        assert config['config']['Labels']['org.opencontainers.image.revision']==SOURCE
        wanted=config['rootfs']['diff_ids']
        paths=descriptor['Layers']
        assert len(paths)==len(wanted)==13
    verified={}
    def measure(stream):
        h=hashlib.sha256()
        size=0
        while block:=stream.read(1024**2):
            size+=len(block)
            assert size<8*1024**3
            h.update(block)
        return 'sha256:'+h.hexdigest(),size
    # Read the payload once in archive order. Never extract layer paths to disk.
    with tarfile.open(ARCHIVE,'r:gz') as ar:
        for entry in ar:
            if entry.name not in paths: continue
            assert entry.isfile() and entry.name not in verified
            raw=ar.extractfile(entry)
            signature=raw.peek(4)[:4]
            if signature.startswith(b'\x1f\x8b'):
                with gzip.GzipFile(fileobj=raw,mode='rb') as stream:
                    verified[entry.name]=measure(stream)
            elif signature==b'\x28\xb5\x2f\xfd':
                with tempfile.TemporaryFile(dir=TEMP) as z:
                    shutil.copyfileobj(raw,z)
                    z.seek(0)
                    with subprocess.Popen(['zstd','-dc'],stdin=z,stdout=subprocess.PIPE,env=clean_env) as child:
                        verified[entry.name]=measure(child.stdout)
                        assert child.wait()==0
            else:
                verified[entry.name]=measure(raw)
    assert [verified[p][0] for p in paths]==wanted
    total=sum(verified[p][1] for p in paths)
    assert 0<total<8*1024**3
    print('JRC_CHECK verified layer streams',len(wanted),total,flush=True)
    return wanted

def load():
    with ARCHIVE.open('rb') as f:
        assert hashlib.file_digest(f,'sha256').hexdigest()==ARCHIVE_SHA
    run('gzip','-t',str(ARCHIVE))
    run('docker','image','load','--input',str(ARCHIVE))
    local=inspect(SAVED)
    print('JRC_CHECK Docker storage bytes',local['bytes'],'original runner bytes',2181026268,flush=True)
    assert 0<local['bytes']<8*1024**3
    wanted=verify_layers()
    assert local['layers']==len(wanted) and local['layer_hash']==sha('\n'.join(wanted).encode())
    assert json.loads(run('docker','image','inspect',SAVED))[0]['RootFS']['Layers']==wanted
    print('JRC_CHECK loaded',json.dumps(local))
    (TEMP/'original.json').write_text(json.dumps(local))

def token(write):
    scope='repository:'+PACKAGE+(':pull,push' if write else ':pull')
    url='https://ghcr.io/token?'+parse.urlencode({'service':'ghcr.io','scope':scope})
    headers={}
    if write:
        auth=base64.b64encode((env['GITHUB_ACTOR']+':'+env['GH_TOKEN']).encode()).decode()
        headers['Authorization']='Basic '+auth
    with opener.open(request.Request(url,headers=headers),timeout=30) as res:
        return json.load(res)['token']

def registry(t, path, absent=False):
    req=request.Request(REGISTRY+path,headers={'Authorization':'Bearer '+t,'Accept':ACCEPT,'Cache-Control':'no-cache'})
    try:
        with opener.open(req,timeout=45) as r:
            assert not absent and r.status==200 and not r.headers.get('Link')
            body=r.read(4*1024**2)
            if path.startswith('manifests/'):
                digest='sha256:'+sha(body)
                assert r.headers['Docker-Content-Digest']==digest
                return digest,json.loads(body)
            return json.loads(body)
    except error.HTTPError as exc:
        if not absent or exc.code!=404: raise
        assert {e['code'] for e in json.load(exc)['errors']}=={'MANIFEST_UNKNOWN'}

def inventory(t, published):
    tags=registry(t,'tags/list?n=5000')
    assert tags['name']==PACKAGE and (TAG in tags['tags'])==published
    previous=sorted(s for s in tags['tags'] if s!=TAG)
    assert len(previous)==225 and sha('\n'.join(previous).encode())==TAGS_HASH
    assert 'latest' not in tags['tags']
    earlier_digest,earlier=registry(t,'manifests/'+EARLIER_TAG)
    assert earlier_digest==EARLIER and earlier['config']['digest']==EARLIER_CONFIG
    medium_digest,medium=registry(t,'manifests/'+INTERMEDIATE_TAG)
    assert medium_digest==INTERMEDIATE and medium['config']['digest']==INTERMEDIATE_CONFIG
    prior_digest,prior=registry(t,'manifests/'+PRIOR_TAG)
    assert prior_digest==PRIOR and prior['config']['digest']==PRIOR_CONFIG
    assert registry(t,'manifests/'+PRIOR)==(PRIOR,prior)
    previous_digest,old=registry(t,'manifests/'+FIGURE_TAG)
    assert previous_digest==FIGURE and old['config']['digest']==FIGURE_CONFIG
    assert registry(t,'manifests/'+FIGURE)==(FIGURE,old)
    fallback_id,fallback=registry(t,'manifests/'+LAYOUT_TAG)
    assert fallback_id==LAYOUT and fallback['config']['digest']==LAYOUT_CONFIG
    assert registry(t,'manifests/'+LAYOUT)==(LAYOUT,fallback)
    assert registry(t,'manifests/sha-ce212336fdfde3b43039e7a2fa1c4071d5281d0e')[0]=='sha256:0b97dfc0322bcdecf08cb918cad8ed963b342cf70b8027298f6012fae902c9a6'
    fallback_id,fallback=registry(t,'manifests/'+SYNC_TAG)
    assert fallback_id==SYNC and fallback['config']['digest']==SYNC_CONFIG
    assert registry(t,'manifests/'+SYNC)==(SYNC,fallback)
    fallback_id,fallback=registry(t,'manifests/'+OLD_TAG)
    assert fallback_id==OLD and fallback['config']['digest']==OLD_CONFIG
    assert registry(t,'manifests/'+OLD)==(OLD,fallback)
    fallback_id,fallback=registry(t,'manifests/'+BIDIR_TAG)
    assert fallback_id==BIDIR and fallback['config']['digest']==BIDIR_CONFIG
    assert registry(t,'manifests/'+BIDIR)==(BIDIR,fallback)
    legacy_digest,legacy=registry(t,'manifests/'+LEGACY_TAG)
    assert legacy_digest==LEGACY and legacy['config']['digest']==LEGACY_CONFIG

def verify_remote(digest,local):
    assert DIGEST.fullmatch(digest) and digest not in (OLD,BIDIR,SYNC,LAYOUT,FIGURE)
    t=token(False)
    inventory(t,True)
    by_tag,manifest=registry(t,'manifests/'+TAG)
    assert by_tag==digest and registry(t,'manifests/'+digest)==(digest,manifest)
    assert manifest['schemaVersion']==2 and manifest['config']['digest']==local['id']==ID
    assert len(manifest['layers'])==local['layers']==13
    assert all(DIGEST.fullmatch(p['digest']) and p['size']>0 for p in manifest['layers'])
    return dict(tag=HML,digest=digest,source=SOURCE,platform='linux/amd64',archive_sha256=ARCHIVE_SHA,
                rollback=OLD,previous_tags=225,compressed_layers=sum(p['size'] for p in manifest['layers']),**local)

def push():
    evidence()
    local=inspect(SAVED)
    assert json.loads((TEMP/'original.json').read_text())==local
    assert not run('docker','image','ls','-q','--filter','reference='+HML)
    run('docker','tag',ID,HML)
    assert inspect(HML)==local
    with tempfile.TemporaryDirectory(dir=TEMP) as directory:
        docker=['docker','--config',directory]
        run(*docker,'login','ghcr.io','-u',env['GITHUB_ACTOR'],'--password-stdin',data=(env['GH_TOKEN']+'\n').encode())
        t=token(True)
        inventory(t,False)
        registry(t,'manifests/'+TAG,absent=True)
        output=run(*docker,'push',HML)
    found=re.findall(r'digest:\s*(sha256:[a-f0-9]{64})',output)
    assert len(found)==1
    digest=found[0]
    print('JRC_CHECK pushed',HML,digest,flush=True)
    with open(env['GITHUB_OUTPUT'],'a') as f:
        f.write('digest='+digest+'\nlayer_hash='+local['layer_hash']+'\n')
    print('JRC_RECEIPT '+json.dumps(verify_remote(digest,local)))

def pull():
    digest=env['PUBLISHED_DIGEST']
    assert DIGEST.fullmatch(digest) and digest not in (OLD,BIDIR,SYNC,LAYOUT,FIGURE)
    assert not run('docker','image','ls','--no-trunc','--quiet','--filter','reference='+NAME+':*')
    assert ID not in run('docker','image','ls','--no-trunc','--quiet').splitlines()
    t=token(False)
    assert registry(t,'manifests/'+TAG)[0]==digest and registry(t,'manifests/'+digest)[1]['config']['digest']==ID
    ref=NAME+'@'+digest
    run('docker','pull','--platform','linux/amd64',ref)
    local=inspect(ref)
    assert local['layer_hash']==env['EXPECTED_LAYERS']
    pulled=json.loads(run('docker','image','inspect',ref))[0]
    assert ref in pulled['RepoDigests']
    receipt=verify_remote(digest,local)
    print('JRC_RECEIPT '+json.dumps(dict(fresh_pull=True,**receipt)))

if __name__=='__main__':
    try:
        if not __debug__: raise RuntimeError('Assertions required')
        authorize()
        {'download':download,'load':load,'push':push,'pull':pull}[sys.argv[1]]()
    except Exception as exc:
        print('JRC_STOP',type(exc).__name__,getattr(exc,'code',None),[i.lineno for i in traceback.extract_tb(exc.__traceback__) if i.filename==__file__])
        sys.exit(1)
