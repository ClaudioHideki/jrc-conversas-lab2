import { expect, test } from '@playwright/test';

const path = '/tests/playwright/fixtures/reply-identity/index.html';

test('confirma e revoga um destinatário individual no chamado', async ({
  page,
}, info) => {
  await page.goto(path);
  await page.getByText('Identidade do destinatário').click();
  await expect(page.getByText('Recepção da matriz')).toBeVisible();
  await expect(page.getByRole('radio')).toHaveCount(1);
  await expect(page.getByText('Conversa nº 81 nesta caixa')).toBeVisible();
  await page.screenshot({ path: info.outputPath('revisar-destinatario.png') });
  await page.getByRole('radio').check();
  await page
    .getByLabel('Justificativa')
    .fill('Identidade confirmada com a solicitante');
  await page.getByRole('button', { name: 'Confirmar destinatário' }).click();
  await expect(
    page.getByText('Destinatário nº 31 confirmado para este chamado e caixa.')
  ).toBeVisible();
  await page.screenshot({
    path: info.outputPath('destinatario-confirmado.png'),
  });
  await page.getByLabel('Justificativa').fill('Solicitante pediu atualização');
  await page.getByRole('button', { name: 'Revogar confirmação' }).click();
  await expect(page.getByRole('radio')).toHaveCount(1);
  expect(
    await page.evaluate(() => document.documentElement.scrollWidth)
  ).toBeLessThanOrEqual(info.project.use.viewport!.width);
});

test('oculta revisão para atendente sem permissão', async ({ page }) => {
  await page.goto(`${path}?agent=1`);
  await expect(page.getByText('Identidade do destinatário')).toHaveCount(0);
});
