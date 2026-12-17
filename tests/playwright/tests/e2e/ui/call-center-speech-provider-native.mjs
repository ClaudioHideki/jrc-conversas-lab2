import { expect } from '@playwright/test';
import fs from 'node:fs';
import { isBrowserApiResponse } from './call-center-browser-api.mjs';
import {
  observeNativeChild,
  preserveNativeChildFailure,
} from './call-center-native-child-failure.mjs';

// Actual account provider APIs and production UI/CSS; no provider key or speech request.
export async function verifyNativeSpeechProviderConfiguration(
  parent,
  info,
  target,
  expectContainedDialog
) {
  expect(process.env.GITHUB_ACTIONS).toBe('true');
  expect(process.env.RUNNER_ENVIRONMENT).toBe('github-hosted');
  expect(process.env.RAILS_ENV).toBe('test');
  expect(process.env.POSTGRES_HOST).toBe('127.0.0.1');
  expect(process.env.POSTGRES_DATABASE).toBe(
    'jrc_sd_bc_portal_concurrency_20261025_test'
  );
  expect(process.env.REDIS_URL).toBe('redis://127.0.0.1:6379/15');
  const page = await parent.context().newPage();
  observeNativeChild(page);
  const account = String(target.account_id);
  const root = `http://127.0.0.1:5387/api/v1/accounts/${account}/jrc_ai/providers`;
  const name = `SYNTHETIC speech configuration ${info.project.name}`;
  const dark = info.project.name.endsWith('dark');
  const errors = [];
  const prohibited = [];
  const screenshots = [];
  const patchStatuses = [];
  let restrictedPage;
  let providerId;
  let endpoint;
  page.on('pageerror', failure => errors.push(failure.message));
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    const local = ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
      url.origin
    );
    const write = !['GET', 'HEAD'].includes(request.method());
    const permittedWrite =
      providerId &&
      request.method() === 'PATCH' &&
      url.pathname ===
        `/api/v1/accounts/${account}/jrc_ai/providers/${providerId}/speech_configuration`;
    if (
      ['http:', 'https:'].includes(url.protocol) &&
      (!local || (write && !permittedWrite))
    ) {
      prohibited.push(`${request.method()} ${url.origin}${url.pathname}`);
      return route.abort('blockedbyclient');
    }
    return route.continue();
  });
  await page.addInitScript(
    ({ auth, isDark }) => {
      Reflect.set(window, '__SYNTHETIC_AUTH__', auth);
      document.addEventListener('DOMContentLoaded', () =>
        document.documentElement.classList.toggle('dark', isDark)
      );
    },
    { auth: target.administrator, isDark: dark }
  );
  const capture = async suffix => {
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth
      )
    ).toBe(true);
    expect(
      await page
        .locator('html')
        .evaluate(node => node.classList.contains('dark'))
    ).toBe(dark);
    const file = `.codex/call-center-native-e2e/${info.project.name}-speech-provider-${suffix}.png`;
    await page.screenshot({ path: file, fullPage: false });
    screenshots.push(file);
  };
  const read = async () => {
    const response = await page.request.get(`${root}/${providerId}`, {
      headers: target.administrator,
    });
    expect(response.status()).toBe(200);
    return response.json();
  };
  const save = async dialog => {
    const pending = page.waitForResponse(response =>
      isBrowserApiResponse(response, page.url(), endpoint, 'PATCH')
    );
    await dialog.locator('[data-speech-save]').click();
    const response = await pending;
    patchStatuses.push(response.status());
    return response;
  };
  try {
    expect(target.operator).toBeTruthy();
    const nativeProfile = await page.request.get(
      'http://127.0.0.1:5387/api/v1/profile',
      { headers: target.administrator }
    );
    expect(nativeProfile.status()).toBe(200);
    const nativeMember = (await nativeProfile.json()).accounts.find(
      row => String(row.id) === account
    );
    expect(nativeMember.role).toBe('administrator');
    expect(nativeMember.custom_role_id ?? null).toBeNull();
    expect(nativeMember.permissions).toContain('administrator');
    const ownedAccount = await page.request.get(
      `http://127.0.0.1:5387/api/v1/accounts/${account}`,
      { headers: target.administrator }
    );
    expect(ownedAccount.status()).toBe(200);
    expect((await ownedAccount.json()).name).toMatch(/^SYNTHETIC pause /);
    const created = await page.request.post(root, {
      headers: target.administrator,
      data: {
        provider: {
          name,
          provider_type: 'openai',
          base_url: 'https://api.openai.com',
          default_model: 'SYNTHETIC chat metadata only',
          active: true,
          default_provider: false,
          settings: { preserved: { synthetic: true } },
        },
      },
    });
    expect(created.status()).toBe(201);
    const initial = await created.json();
    providerId = String(initial.id);
    expect(providerId).toMatch(/^[1-9][0-9]*$/);
    expect(initial.api_key_configured).toBe(false);
    expect(initial.default_provider).toBe(false);
    expect(initial.settings).not.toHaveProperty('institutional_speech');
    expect(initial.speech_capabilities.configuration_available).toBe(true);
    expect(initial.speech_capabilities.external_capability_homologated).toBe(
      false
    );
    endpoint = `${root}/${providerId}/speech_configuration`;
    await page.goto(
      `/app/accounts/${account}/inteligencia/provedores?native_navigation=1`
    );
    const card = page
      .locator('article')
      .filter({ has: page.getByRole('heading', { name, exact: true }) });
    await expect(card).toHaveCount(1);
    const open = card.getByRole('button', {
      name: 'Configurar síntese de voz',
      exact: true,
    });
    await open.click();
    await expectContainedDialog(page);
    let dialog = page.getByRole('dialog');
    await expect(
      dialog.getByText('Síntese de voz pelo provedor da conta', { exact: true })
    ).toBeVisible();
    await expect(dialog.locator('[data-speech-enabled]')).not.toBeChecked();
    await expect(dialog.locator('[data-speech-model]')).toHaveValue('');
    await expect(dialog.locator('[data-speech-save]')).toBeDisabled();
    await dialog.locator('[data-speech-enabled]').check();
    await dialog.locator('[data-speech-model]').selectOption('gpt-4o-mini-tts');
    await expect(dialog.locator('[data-speech-save]')).toBeDisabled();
    await dialog.locator('[data-speech-reviewed]').check();
    await expect(dialog.locator('[data-speech-save]')).toBeEnabled();
    await capture('reviewed');
    expect((await save(dialog)).status()).toBe(200);
    await expect(dialog).toBeHidden();
    const first = await read();
    expect(initial.settings.usage_policy).toBe('provider');
    expect(first.settings).toEqual({
      usage_policy: 'provider',
      preserved: { synthetic: true },
      institutional_speech: {
        enabled: true,
        adapter: 'openai_speech_v1',
        model: 'gpt-4o-mini-tts',
      },
    });
    expect(first.default_model).toBe('SYNTHETIC chat metadata only');
    expect(first.default_provider).toBe(false);
    expect(first.api_key_configured).toBe(false);

    await page.reload();
    await expect(open).toBeVisible();
    await open.click();
    await expectContainedDialog(page);
    dialog = page.getByRole('dialog');
    await expect(dialog.locator('[data-speech-model]')).toHaveValue(
      'gpt-4o-mini-tts'
    );
    await expect(dialog.locator('[data-speech-reviewed]')).not.toBeChecked();
    await dialog.locator('[data-speech-model]').selectOption('tts-1-hd');
    await dialog.locator('[data-speech-reviewed]').check();
    const concurrent = await page.request.patch(endpoint, {
      headers: target.administrator,
      data: {
        speech: { enabled: false, model: null },
        expected_revision: first.speech_capabilities.revision,
      },
    });
    expect(concurrent.status()).toBe(200);
    expect((await save(dialog)).status()).toBe(409);
    await expect(dialog.locator('[role="alert"]')).toContainText(
      'O provedor foi alterado.'
    );
    await expect(dialog.locator('[data-speech-model]')).toHaveValue('tts-1-hd');
    await expect(dialog.locator('[data-speech-save]')).toBeDisabled();
    await capture('conflict');
    await dialog
      .getByRole('button', { name: 'Recarregar e revisar', exact: true })
      .click();
    await expect(dialog.locator('[data-speech-enabled]')).not.toBeChecked();
    await expect(dialog.locator('[data-speech-model]')).toHaveValue('');
    await expect(dialog.locator('[data-speech-reviewed]')).not.toBeChecked();
    await dialog.locator('[data-speech-enabled]').check();
    await dialog.locator('[data-speech-model]').selectOption('tts-1');
    await dialog.locator('[data-speech-reviewed]').check();
    expect((await save(dialog)).status()).toBe(200);
    await expect(dialog).toBeHidden();

    await page.reload();
    await open.click();
    await expectContainedDialog(page);
    dialog = page.getByRole('dialog');
    await expect(dialog.locator('[data-speech-model]')).toHaveValue('tts-1');
    await expect(dialog.locator('[data-speech-reviewed]')).not.toBeChecked();
    await capture('persisted');
    await dialog.getByRole('button', { name: 'Cancelar', exact: true }).click();
    await expect(dialog).toBeHidden();
    const final = await read();
    expect(final.settings.institutional_speech).toEqual({
      enabled: true,
      adapter: 'openai_speech_v1',
      model: 'tts-1',
    });
    expect(final.settings.usage_policy).toBe(initial.settings.usage_policy);
    expect(final.settings.preserved).toEqual({ synthetic: true });
    expect(final.api_key_configured).toBe(false);

    const actor = await page.request.get(
      'http://127.0.0.1:5387/api/v1/profile',
      { headers: target.operator }
    );
    expect(actor.status()).toBe(200);
    const operator = await actor.json();
    expect(operator.accounts.find(row => String(row.id) === account).role).toBe(
      'agent'
    );
    const denied = await page.request.patch(endpoint, {
      headers: target.operator,
      data: {
        speech: { enabled: false, model: null },
        expected_revision: final.speech_capabilities.revision,
      },
    });
    expect(denied.status()).toBe(401);
    expect((await read()).speech_capabilities.revision).toBe(
      final.speech_capabilities.revision
    );
    const scopedProfile = await page.request.get(
      'http://127.0.0.1:5387/api/v1/profile',
      { headers: target.scoped }
    );
    expect(scopedProfile.status()).toBe(200);
    const scopedMember = (await scopedProfile.json()).accounts.find(
      row => String(row.id) === account
    );
    expect(scopedMember.role).toBe('administrator');
    expect(Number(scopedMember.custom_role_id)).toBeGreaterThan(0);
    expect(scopedMember.permissions).not.toContain('administrator');
    const restricted = await page.request.patch(endpoint, {
      headers: target.scoped,
      data: {
        speech: { enabled: false, model: null },
        expected_revision: final.speech_capabilities.revision,
      },
    });
    expect(restricted.status()).toBe(401);
    restrictedPage = await parent.context().newPage();
    observeNativeChild(restrictedPage);
    restrictedPage.on('pageerror', failure => errors.push(failure.message));
    await restrictedPage.route('**/*', route => {
      const request = route.request();
      const url = new URL(request.url());
      const local = ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
        url.origin
      );
      if (
        ['http:', 'https:'].includes(url.protocol) &&
        (!local || !['GET', 'HEAD'].includes(request.method()))
      ) {
        prohibited.push(`${request.method()} ${url.origin}${url.pathname}`);
        return route.abort('blockedbyclient');
      }
      return route.continue();
    });
    await restrictedPage.addInitScript(
      ({ auth, isDark }) => {
        Reflect.set(window, '__SYNTHETIC_AUTH__', auth);
        document.addEventListener('DOMContentLoaded', () =>
          document.documentElement.classList.toggle('dark', isDark)
        );
      },
      { auth: target.scoped, isDark: dark }
    );
    await restrictedPage.goto(
      `/app/accounts/${account}/inteligencia/provedores?native_navigation=1`
    );
    await expect(
      restrictedPage.getByText(
        'Negado pela verificação nativa de rota no ambiente sintético.',
        { exact: true }
      )
    ).toBeVisible();
    await expect(
      restrictedPage.getByRole('button', {
        name: 'Configurar síntese de voz',
        exact: true,
      })
    ).toHaveCount(0);
    const restrictedScreenshot = `.codex/call-center-native-e2e/${info.project.name}-speech-provider-restricted.png`;
    await restrictedPage.screenshot({
      path: restrictedScreenshot,
      fullPage: false,
    });
    screenshots.push(restrictedScreenshot);
    expect((await read()).speech_capabilities.revision).toBe(
      final.speech_capabilities.revision
    );
    expect(patchStatuses).toEqual([200, 409, 200]);
    expect(errors).toEqual([]);
    expect(prohibited).toEqual([]);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-speech-provider.json`,
      JSON.stringify(
        {
          product_sha: process.env.GITHUB_SHA,
          project: info.project.name,
          account_id: account,
          provider_id: providerId,
          synthetic: true,
          actual_dark_theme: dark,
          current_account_and_native_administrator: true,
          explicit_model_and_review: true,
          persisted_and_reloaded: true,
          concurrent_revision_refused: true,
          conflict_preserved_selection: true,
          reload_requires_new_review: true,
          agent_denied_status: denied.status(),
          restricted_administrator_denied_status: restricted.status(),
          native_restricted_profile_route_denied: true,
          chat_settings_and_default_preserved: true,
          no_credential_configured: true,
          native_patch_statuses: patchStatuses,
          page_errors: errors,
          prohibited_requests: prohibited,
          screenshots,
          actual_provider_generation_executed: false,
          external_homologation: false,
          whole_synthesis_wizard_or_figure_accepted: false,
        },
        null,
        2
      ) + '\n'
    );
  } catch (failure) {
    await preserveNativeChildFailure(
      info,
      'speech-provider',
      [page, restrictedPage].filter(Boolean)
    ).catch(() => null);
    throw failure;
  } finally {
    if (restrictedPage) await restrictedPage.close();
    await page.close();
  }
}
