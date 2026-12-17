import { createApp, h } from 'vue';
import { createI18n } from 'vue-i18n';
import ReplyIdentityPanel from 'dashboard/routes/dashboard/serviceDesk/components/ReplyIdentityPanel.vue';
import messages from 'dashboard/i18n/locale/pt_BR/jrcServiceDesk.json';
import '../../../../app/javascript/dashboard/assets/scss/app.scss';

const ticket = {
  id: '20',
  account_id: '1',
  permissions: {
    manage_reply_identity: !new URLSearchParams(window.location.search).has(
      'agent'
    ),
  },
};

const candidates = [
  {
    id: '31',
    name: 'Mariana Oliveira',
    company: 'Empresa Exemplo',
    kind: 'person',
    conversations: [{ id: '44', number: '81' }],
  },
  {
    id: '32',
    name: 'Recepção da matriz',
    company: 'Empresa Exemplo',
    kind: 'organization',
    conversations: [],
  },
];
let identity = null;
window.axios = {
  async get(url, options) {
    if (url !== '/api/v1/accounts/1/jrc_service_desk/tickets/20/reply_identity')
      throw Error('Unexpected URL');
    if (!options.params.inbox_id)
      return {
        data: {
          inboxes: [
            { id: '10', name: 'WhatsApp Suporte', channel: 'whatsapp' },
          ],
        },
      };
    return {
      data: {
        identity,
        shared: true,
        company: 'Empresa Exemplo',
        establishment: 'Filial Centro',
        candidates,
      },
    };
  },
  async post(_url, payload) {
    if (
      payload.inbox_id !== '10' ||
      payload.recipient_id !== '31' ||
      payload.conversation_id !== '44' ||
      !payload.reason
    )
      throw Error('Unexpected recipient selection');
    identity = { id: '70', recipient_id: '31', status: 'confirmed' };
    return { data: { identity } };
  },
  async delete(_url, { data }) {
    if (data.identity_id !== '70' || !data.reason)
      throw Error('Unexpected revocation');
    identity = null;
    return { data: { identity: null } };
  },
};

createApp({
  render: () =>
    h('main', { class: 'mx-auto grid max-w-3xl gap-4 p-4 sm:p-8' }, [
      h('header', { class: 'grid gap-1' }, [
        h(
          'p',
          { class: 'text-sm text-n-slate-11' },
          'Service Desk / Chamados / #20'
        ),
        h(
          'h1',
          { class: 'text-xl font-semibold text-n-slate-12' },
          'Chamado de teste'
        ),
      ]),
      h(ReplyIdentityPanel, { ticket }),
    ]),
})
  .use(
    createI18n({
      legacy: false,
      locale: 'pt_BR',
      messages: { pt_BR: messages },
    })
  )
  .mount('#app');
