import { config, mount, flushPromises } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import ptBR from 'dashboard/i18n/locale/pt_BR';
import { reactive, ref } from 'vue';
import JrcAiSettingsPage from '../JrcAiSettingsPage.vue';
import api from 'dashboard/api/jrcAi';
import { useAlert } from 'dashboard/composables';

let role;
let route;
vi.mock('vue-router', async importOriginal => ({
  ...(await importOriginal()),
  useRoute: () => route,
}));
vi.mock('dashboard/composables/store', () => ({ useMapGetter: () => role }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/api/jrcAi', () => ({
  default: {
    providers: vi.fn(),
    providerModels: vi.fn(),
    usage: vi.fn(),
    makeDefault: vi.fn(),
    deleteProvider: vi.fn(),
    createProvider: vi.fn(),
    updateProvider: vi.fn(),
  },
}));

describe('AI provider actions', () => {
  let wrapper;
  const originalPlugins = config.global.plugins;
  beforeEach(() => {
    vi.clearAllMocks();
    role = ref('administrator');
    route = reactive({ params: { accountId: '1' } });
    api.providerModels.mockResolvedValue({
      data: { models: [{ id: 'test-model', name: 'Test model' }] },
    });
    api.providers.mockResolvedValue({
      data: [{ id: 7, name: 'Local test', status: 'configured' }],
    });
    api.usage.mockResolvedValue({
      data: { totals: {}, by_agent: [], by_model: [], by_user: [], recent: [] },
    });
    vi.spyOn(window, 'confirm').mockReturnValue(true);
  });
  afterEach(() => {
    wrapper?.unmount();
    config.global.plugins = originalPlugins;
    document.documentElement.classList.remove('dark');
    vi.restoreAllMocks();
  });

  it('loads Brazilian labels for native audio queues and synthesis', () => {
    expect(ptBR.JRC_CONTACT_CENTER_AUDIO_QUEUES.TITLE).toBe(
      'Vínculos locais com filas'
    );
    expect(ptBR.JRC_CONTACT_CENTER_SYNTHESIS.TITLE).toBe(
      'Gerar mensagem com o NICO'
    );
  });

  it.each([false, true])(
    'keeps localized labels and the hero foreground with dark=%s',
    async dark => {
      document.documentElement.classList.toggle('dark', dark);
      config.global.plugins = [
        createI18n({
          legacy: false,
          locale: 'pt_BR',
          messages: { pt_BR: ptBR },
        }),
      ];
      api.providers.mockResolvedValueOnce({
        data: [
          {
            id: 7,
            name: 'Teste',
            status: 'configured',
            api_key_configured: true,
          },
        ],
      });
      wrapper = mount(JrcAiSettingsPage);
      await flushPromises();
      expect(wrapper.get('header').classes()).toContain('text-white');
      expect(wrapper.get('header h1').classes()).toContain('text-inherit');
      expect(wrapper.get('header p').classes()).toContain('text-blue-50/90');
      expect(wrapper.text()).toContain('Chave cadastrada');
      expect(wrapper.text()).toContain('Chave cadastrada');
      expect(wrapper.text()).not.toContain('API Key');
      expect(wrapper.get('[data-configure-speech]').text()).toBe(
        'Configurar síntese de voz'
      );
      await wrapper
        .findAll('button')
        .find(button => button.text() === 'Novo provedor')
        .trigger('click');
      expect(wrapper.get('form').text()).toContain('Chave da API');
      expect(wrapper.get('form input[type="password"]').element.value).toBe('');
    }
  );

  it.each([
    ['Definir como padrão', 'makeDefault'],
    ['Excluir', 'deleteProvider'],
  ])(
    'reports a failed %s without pretending success or losing the provider',
    async (label, method) => {
      api[method].mockRejectedValueOnce(new Error('test failure'));
      wrapper = mount(JrcAiSettingsPage);
      await flushPromises();
      await wrapper
        .findAll('button')
        .find(button => button.text() === label)
        .trigger('click');
      await flushPromises();
      expect(api[method]).toHaveBeenCalledExactlyOnceWith(7);
      expect(useAlert).toHaveBeenCalledOnce();
      expect(useAlert.mock.calls[0][0]).not.toMatch(/atualizado|removido/);
      expect(wrapper.text()).toContain('Local test');
    }
  );

  it('does not query administrative providers for an agent', async () => {
    role.value = 'agent';
    wrapper = mount(JrcAiSettingsPage);
    await flushPromises();
    expect(api.providers).not.toHaveBeenCalled();
    expect(api.usage).not.toHaveBeenCalled();
    expect(wrapper.text()).toContain('Acesso administrativo');
  });

  it('does not delete when confirmation is cancelled', async () => {
    window.confirm.mockReturnValue(false);
    wrapper = mount(JrcAiSettingsPage);
    await flushPromises();
    await wrapper
      .findAll('button')
      .find(button => button.text() === 'Excluir')
      .trigger('click');
    expect(api.deleteProvider).not.toHaveBeenCalled();
  });

  it('keeps the provider dialog scrollable and closes it without saving', async () => {
    wrapper = mount(JrcAiSettingsPage);
    await flushPromises();
    await wrapper
      .findAll('button')
      .find(button => button.text() === 'Novo provedor')
      .trigger('click');
    const form = wrapper.get('form');
    expect(form.classes()).toContain('overflow-y-auto');
    expect(form.classes()).toContain('overscroll-contain');
    expect(form.classes()).toContain('max-h-[calc(100dvh-2rem)]');
    expect(form.classes()).toContain('bg-n-solid-2');
    expect(form.get('input[type="password"]').classes()).toContain(
      'text-n-slate-12'
    );
    await form.get('button[aria-label="Close"]').trigger('click');
    expect(wrapper.find('form').exists()).toBe(false);
  });

  it('opens speech settings in the existing provider page with the current account and provider', async () => {
    wrapper = mount(JrcAiSettingsPage, {
      global: { stubs: { ProviderSpeechConfiguration: true } },
    });
    await flushPromises();
    await wrapper.get('[data-configure-speech]').trigger('click');
    const popup = wrapper.findComponent({
      name: 'ProviderSpeechConfiguration',
    });
    expect(popup.exists()).toBe(true);
    expect(popup.props('accountId')).toBe('1');
    expect(popup.props('provider').id).toBe(7);
    expect(api.makeDefault).not.toHaveBeenCalled();
  });

  it('withdraws the popup and account provider data when the current role loses administrative access', async () => {
    wrapper = mount(JrcAiSettingsPage, {
      global: { stubs: { ProviderSpeechConfiguration: true } },
    });
    await flushPromises();
    await wrapper.get('[data-configure-speech]').trigger('click');
    role.value = 'agent';
    await flushPromises();
    expect(
      wrapper.findComponent({ name: 'ProviderSpeechConfiguration' }).exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('Local test');
    expect(wrapper.find('[data-configure-speech]').exists()).toBe(false);
  });

  it('ignores a late provider list response belonging to the account that was left', async () => {
    let previousResponse;
    api.providers.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          previousResponse = resolve;
        })
    );
    api.providers.mockResolvedValueOnce({
      data: [
        { id: 8, name: 'SYNTHETIC current account', status: 'configured' },
      ],
    });
    wrapper = mount(JrcAiSettingsPage);
    route.params.accountId = '2';
    await flushPromises();
    previousResponse({
      data: [
        { id: 7, name: 'SYNTHETIC withdrawn account', status: 'configured' },
      ],
    });
    await flushPromises();
    expect(wrapper.text()).toContain('SYNTHETIC current account');
    expect(api.providers).toHaveBeenCalledWith('2');
    expect(api.usage).toHaveBeenCalledWith('2');
    expect(wrapper.text()).not.toContain('SYNTHETIC withdrawn account');
  });

  it('configures a new connection with provider-managed usage without monthly values', async () => {
    api.createProvider.mockResolvedValueOnce({ data: {} });
    wrapper = mount(JrcAiSettingsPage);
    await flushPromises();
    await wrapper
      .findAll('button')
      .find(button => button.text() === 'Novo provedor')
      .trigger('click');
    const form = wrapper.get('form');
    expect(form.findAll('select').at(-1).element.value).toBe('provider');
    expect(form.findAll('input[type="number"]')).toHaveLength(0);
    await form.get('input[type="password"]').setValue('test-only-key');
    await flushPromises();
    await form
      .findAll('label')
      .find(label => label.text().includes('Modelo padrão'))
      .get('select')
      .setValue('test-model');
    await form.trigger('submit');
    await flushPromises();
    expect(api.createProvider).toHaveBeenCalledWith(
      expect.objectContaining({
        default_model: 'test-model',
        monthly_token_limit: null,
        monthly_budget_cents: null,
        settings: { usage_policy: 'provider' },
      })
    );
  });

  it('shows only confirmed token usage without estimates or uncertain capacity', async () => {
    api.usage.mockResolvedValueOnce({
      data: {
        totals: {
          tokens_today: 109,
          total_tokens: 109,
          input_tokens: 77,
          output_tokens: 32,
          executions: 1,
        },
        by_agent: [],
        by_model: [],
        by_user: [],
        recent: [],
      },
    });
    wrapper = mount(JrcAiSettingsPage, { props: { initialTab: 'usage' } });
    await flushPromises();
    expect(wrapper.text()).toContain('Tokens confirmados no mês');
    expect(wrapper.text()).toContain('109');
    expect(wrapper.text()).toContain('77');
    expect(wrapper.text()).toContain('32');
    expect(wrapper.text()).not.toMatch(
      /Tokens estimados|Histórico sem classificação|Custo estimado|reservados|incerto/i
    );
  });
});
