import { verifyNativeContextNico } from './call-center-context-nico-native.mjs';
import { isBrowserApiResponse } from './call-center-browser-api.mjs';
import { proveOwnedMediaFailure } from './call-center-owned-media-failure.mjs';
import { expect } from '@playwright/test';
import fs from 'node:fs';
import { measureLocatorTextContrast as measureTextContrast } from './call-center-text-contrast.mjs';

// Extend the same four native quality cases, using existing authenticated call and customer-master APIs.
export async function verifyNativeRecordingContext(
  page,
  listener,
  info,
  target,
  capture
) {
  await page
    .locator('[data-quality-review]')
    .getByRole('button', { name: 'Cancelar', exact: true })
    .click();
  const fetched = page.waitForResponse(response =>
    new URL(response.url()).pathname.startsWith(
      `/api/v1/accounts/${target.account_id}/jrc_contact_center/call_sessions/`
    )
  );
  const qualityPath = `/api/v1/accounts/${target.account_id}/jrc_contact_center/recordings/${target.recordings.allowed.id}/quality_review`;
  const qualityRead = page.waitForResponse(item =>
    isBrowserApiResponse(
      item,
      page.url(),
      new URL(qualityPath, 'http://127.0.0.1:5387').href,
      'GET'
    )
  );
  await page.locator('[data-recording-context-open]').click();
  const [response, qualityResponse] = await Promise.all([fetched, qualityRead]);
  expect(qualityResponse.status()).toBe(200);
  const quality = await qualityResponse.json();
  expect(response.status()).toBe(200);
  const context = await response.json();
  expect(String(context.account_id)).toBe(String(target.account_id));
  expect(context.item.external_session_id).toBe(
    target.recordings.allowed.call_id
  );
  expect(context.item.customer.status).toBe('identified');
  expect(context.item.customer.identity_source).toBe('call_contact_link');
  expect(context.item.customer.ambiguous).toBe(false);
  expect(context.item.customer.contacts).toHaveLength(1);
  expect(context.item.customer.directory.contact_id).toBe(
    String(context.item.contact_id)
  );
  const panel = page.locator('[data-recording-call-context]');
  expect(context.item.attendant.name).toEqual(expect.any(String));
  expect(context.item.attendant.name.length).toBeGreaterThan(0);
  await expect(panel.locator('[data-recording-context-agent]')).toHaveText(
    context.item.attendant.name
  );
  await expect(panel.locator('[data-recording-context-contact]')).toHaveText(
    'SYNTHETIC linked recording customer'
  );
  await expect(panel.locator('[data-recording-context-company]')).toHaveText(
    context.item.customer.contacts[0].company.name
  );
  await verifyNativeContextNico(page, info, target, panel, quality, context);
  const nativeUnit = context.item.customer.unit;
  expect(String(nativeUnit.id)).toBe(String(context.item.current_unit_id));
  expect(nativeUnit.name).toEqual(expect.any(String));
  expect(Number.isFinite(Date.parse(nativeUnit.updated_at))).toBe(true);
  const unitOrigin = panel.locator('[data-recording-context-unit-origin]');
  await expect(unitOrigin).toContainText('Cadastro de unidades do Call Center');
  await expect(panel.locator('[data-recording-context-unit]')).toHaveText(
    nativeUnit.name
  );
  await expect(
    panel.locator('[data-recording-context-unit-updated]')
  ).toHaveAttribute('datetime', nativeUnit.updated_at);
  await expect(unitOrigin).toContainText(
    nativeUnit.status === 'active' ? 'Unidade ativa' : 'Unidade inativa'
  );
  await unitOrigin.scrollIntoViewIfNeeded();
  await expect(unitOrigin).toBeInViewport();
  const unitContrast = await measureTextContrast(
    unitOrigin.locator('dt').first()
  );
  expect(unitContrast.ratio).toBeGreaterThanOrEqual(4.5);
  await capture(page, 'native-unit-source-update');
  const nativeContact = context.item.customer.contacts[0];
  expect(Number.isFinite(Date.parse(nativeContact.updated_at))).toBe(true);
  expect(Number.isFinite(Date.parse(nativeContact.company.updated_at))).toBe(
    true
  );
  const contactOrigin = panel.locator(
    '[data-recording-context-contact-origin]'
  );
  const companyOrigin = panel.locator(
    '[data-recording-context-company-origin]'
  );
  await expect(contactOrigin).toContainText('Cadastro de contatos');
  await expect(contactOrigin).toContainText(
    'Identidade confirmada pelo vínculo da chamada'
  );
  await expect(companyOrigin).toContainText('Cadastro Mestre — Empresas');
  await expect(
    panel.locator('[data-recording-context-contact-updated]')
  ).toHaveAttribute('datetime', nativeContact.updated_at);
  await expect(
    panel.locator('[data-recording-context-company-updated]')
  ).toHaveAttribute('datetime', nativeContact.company.updated_at);
  if (typeof nativeContact.company.active === 'boolean')
    await expect(companyOrigin).toContainText(
      nativeContact.company.active ? 'Empresa ativa' : 'Empresa inativa'
    );
  else await expect(companyOrigin).toContainText('Não informado pela origem');
  await contactOrigin.scrollIntoViewIfNeeded();
  await expect(contactOrigin).toBeInViewport();
  const contactOriginContrast = await measureTextContrast(
    contactOrigin.locator('dt').first()
  );
  expect(contactOriginContrast.ratio).toBeGreaterThanOrEqual(4.5);
  await capture(page, 'native-contact-source-update');
  await companyOrigin.scrollIntoViewIfNeeded();
  await expect(companyOrigin).toBeInViewport();
  const companyOriginContrast = await measureTextContrast(
    companyOrigin.locator('dt').first()
  );
  expect(companyOriginContrast.ratio).toBeGreaterThanOrEqual(4.5);
  await capture(page, 'native-company-source-update');
  const criteria = panel.locator('[data-recording-context-indicator-criteria]');
  await expect(criteria).toBeVisible();
  await criteria.locator('summary').click();
  await expect(criteria).toContainText(
    'Sem recorte adicional de datas nesta consulta'
  );
  await expect(criteria).toContainText(
    'Uma fonte sem acesso permanece indisponível'
  );
  await expect(criteria).toContainText('oportunidades em aberto');
  await expect(criteria).toContainText(
    'chamados em fases aberta ou aguardando'
  );
  await expect(criteria).toContainText(
    'Projetos: planejados, ativos ou em pausa'
  );
  await criteria.scrollIntoViewIfNeeded();
  await expect(criteria).toContainText('o valor em oportunidades soma');
  await expect(criteria).toContainText('o MRR soma as mensalidades');
  await expect(criteria).toContainText('próximo vencimento a partir de hoje');
  await expect(criteria).toContainText(
    'A janela de aviso usa os dias definidos em cada contrato'
  );
  const criteriaContrast = await measureTextContrast(
    criteria.locator('summary')
  );
  expect(criteriaContrast.ratio).toBeGreaterThanOrEqual(4.5);
  await capture(page, 'native-indicator-criteria');
  const contrast = await measureTextContrast(
    panel.locator('[data-recording-context-contact]')
  );
  expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
  await panel.scrollIntoViewIfNeeded();
  await capture(page, 'native-call-context');
  const contactPath = `/api/v1/accounts/${target.account_id}/customers/contacts/${context.item.contact_id}`;
  const masterReads = Promise.all(
    [contactPath, `${contactPath}/overview`].map(path =>
      page.waitForResponse(
        item =>
          item.request().method() === 'GET' &&
          new URL(item.url()).pathname === path
      )
    )
  );
  await panel.locator('[data-open-linked-master]').click();
  const [contactResponse, overviewResponse] = await masterReads;
  expect(contactResponse.status()).toBe(200);
  expect(overviewResponse.status()).toBe(200);
  expect((await contactResponse.json()).payload.name).toBe(
    'SYNTHETIC linked recording customer'
  );
  const master = page.getByRole('dialog').last();
  await expect(
    master.getByRole('heading', {
      name: 'SYNTHETIC linked recording customer',
      exact: true,
    })
  ).toBeVisible();
  await capture(page, 'existing-native-customer-master');
  await master.press('Escape');
  const historyButton = panel.locator('[data-open-linked-history]');
  await expect(historyButton).toBeVisible();
  await expect(historyButton).toBeEnabled();
  const initialHistoryContrast = await measureTextContrast(historyButton);
  const historyTransitionState = await historyButton.evaluate(element => {
    const style = getComputedStyle(element);
    return {
      duration: style.transitionDuration,
      property: style.transitionProperty,
      animations: element.getAnimations().map(animation => ({
        kind: animation.constructor.name,
        state: animation.playState,
      })),
    };
  });
  await expect
    .poll(
      () =>
        historyButton.evaluate(
          element =>
            element
              .getAnimations()
              .filter(
                animation =>
                  animation instanceof CSSTransition &&
                  animation.playState === 'running'
              ).length
        ),
      { message: 'Native button re-enable color transitions have completed' }
    )
    .toBe(0);
  const historyContrast = await measureTextContrast(historyButton);
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-history-button-transition.json`,
    JSON.stringify({
      sha: process.env.GITHUB_SHA,
      project: info.project.name,
      diagnostic_only_not_approval: true,
      initial: initialHistoryContrast,
      transitions: historyTransitionState,
      settled: historyContrast,
      animations_disabled: false,
      contrast_threshold: 4.5,
    })
  );
  expect(historyContrast.ratio).toBeGreaterThanOrEqual(4.5);
  const timelinePath = `/api/v1/accounts/${target.account_id}/customers/contacts/${context.item.contact_id}/timeline`;
  const timelineResponse = page.waitForResponse(
    item =>
      item.request().method() === 'GET' &&
      new URL(item.url()).pathname === timelinePath
  );
  await historyButton.click();
  const nativeHistoryResponse = await timelineResponse;
  expect(nativeHistoryResponse.status()).toBe(200);
  const nativeHistory = await nativeHistoryResponse.json();
  expect(Array.isArray(nativeHistory.payload)).toBe(true);
  const nativeHistoryPanel = page.locator('[data-native-contact-history]');
  await expect(nativeHistoryPanel).toBeVisible();
  await expect(nativeHistoryPanel.locator('ol > li')).toHaveCount(
    nativeHistory.payload.length
  );
  await capture(page, 'existing-native-customer-history');
  await page.getByRole('dialog').last().press('Escape');
  await expect(panel).toBeVisible();

  // Real browser resource failure, not an intercepted API or a manufactured error event.
  // This proves local media/transcript independence, never external PABX availability.
  const mediaFailure = await listener
    .locator('[data-recording-selected] audio')
    .evaluate(proveOwnedMediaFailure);
  expect(Number.isInteger(mediaFailure.code)).toBe(true);
  expect(mediaFailure.code).toBeGreaterThan(0);
  expect(mediaFailure.trusted_browser_event).toBe(true);
  expect(mediaFailure.actual_authorized_audio_bytes).toBeGreaterThan(0);
  expect(mediaFailure.revoked_before_first_load).toBe(true);
  await expect(listener.locator('[data-recording-selected] audio')).toHaveCount(
    0
  );
  await expect(
    listener.locator('[data-recording-selected] > [role="alert"]')
  ).toBeVisible();
  await expect(listener.locator('[data-transcript-text]')).toHaveText(
    'SYNTHETIC original transcript never changed'
  );
  await capture(listener, 'transcript-after-real-media-resource-failure');
  const reads = [];
  listener.on('request', request => {
    if (new URL(request.url()).pathname.includes('/call_sessions/'))
      reads.push(request.url());
  });
  await listener.locator('[data-recording-context-open]').click();
  const denied = listener.locator('[data-recording-call-context]');
  await expect(denied.getByRole('alert')).toContainText('não está autorizado');
  await expect(denied.locator('[data-open-linked-master]')).toHaveCount(0);
  await expect(denied.locator('[data-recording-context-agent]')).toHaveCount(0);
  await expect(
    denied.locator('[data-recording-context-unit-origin]')
  ).toHaveCount(0);
  await expect(denied.locator('[data-open-linked-history]')).toHaveCount(0);
  await expect(
    denied.locator('[data-recording-context-contact-origin]')
  ).toHaveCount(0);
  await expect(
    denied.locator('[data-recording-context-company-origin]')
  ).toHaveCount(0);
  await expect(denied).not.toContainText('SYNTHETIC linked recording customer');
  expect(reads).toEqual([]);
  await capture(listener, 'native-call-context-restricted');
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-recording-context-native.json`,
    JSON.stringify(
      {
        sha: process.env.GITHUB_SHA,
        project: info.project.name,
        account_id: String(target.account_id),
        recording_id: target.recordings.allowed.id,
        synthetic: true,
        context,
        contrast,
        actual_dark_theme: await page.evaluate(() =>
          document.documentElement.classList.contains('dark')
        ),
        reused_existing_call_API: true,
        native_source_updates_match_authorized_response: true,
        native_operational_unit_matches_authorized_source: true,
        native_unit_scope_is_not_a_new_directory_or_configure_grant: true,
        unit_source_contrast: unitContrast,
        native_company_state_not_inferred: true,
        native_indicator_scope_window_and_existing_state_criteria_visible: true,
        native_indicator_criteria_no_new_metric_formula: true,
        indicator_criteria_contrast: criteriaContrast,
        source_updates_not_rendered_to_listener_without_operate: true,
        contact_source_contrast: contactOriginContrast,
        company_source_contrast: companyOriginContrast,
        native_attendant_matches_authorized_source: true,
        no_attendant_lookup_for_listener_without_operate: true,
        explicit_native_call_contact_link_verified: true,
        native_directory_permission_separate_from_recording_listen: true,
        real_existing_master_dialog_loaded: true,
        native_full_history: {
          exact_account_and_contact_path: timelinePath,
          actual_native_GET: true,
          status: nativeHistoryResponse.status(),
          items: nativeHistory.payload.length,
          native_panel_items_match_response: true,
          no_new_customer_module_route_or_grant: true,
          contrast: historyContrast,
          first_post_close_contrast: initialHistoryContrast,
          native_color_transition_state: historyTransitionState,
          native_transitions_settled_before_measurement: true,
        },
        media_failure: mediaFailure,
        authorized_transcript_remained_visible_after_actual_blob_failure: true,
        listener_without_operate_received_no_customer_context: true,
        no_new_customer_module_or_provider_operation: true,
        screenshots: [
          'native-call-context',
          'native-unit-source-update',
          'native-contact-source-update',
          'native-company-source-update',
          'native-indicator-criteria',
          'existing-native-customer-master',
          'existing-native-customer-history',
          'transcript-after-real-media-resource-failure',
          'native-call-context-restricted',
        ].map(
          name =>
            `.codex/call-center-native-e2e/${info.project.name}-quality-${name}.png`
        ),
        complete_five_tab_composition_accepted: false,
        whole_figure21_accepted: false,
      },
      null,
      2
    )
  );
}
