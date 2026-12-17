import { defineConfig } from '@playwright/test';

const url = 'http://127.0.0.1:5237';
export default defineConfig({
  testDir: './tests/e2e/ui',
  testMatch: 'reply-identity.spec.ts',
  outputDir: 'test-results/reply-identity',
  workers: 1,
  use: {
    baseURL: url,
    channel: process.env.JRC_REPLY_IDENTITY_BROWSER || undefined,
  },
  projects: [
    { name: 'desktop', use: { viewport: { width: 1440, height: 900 } } },
    { name: 'mobile', use: { viewport: { width: 390, height: 844 } } },
  ],
  webServer: {
    command:
      'node node_modules/vite/bin/vite.js preview --config tests/playwright/fixtures/reply-identity/vite.config.mjs',
    cwd: '../..',
    url: `${url}/tests/playwright/fixtures/reply-identity/index.html`,
    timeout: 60000,
  },
});
