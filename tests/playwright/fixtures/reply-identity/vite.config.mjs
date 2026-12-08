import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';
import { fileURLToPath } from 'node:url';
import { aliases, vueOptions } from '../../../../vite.shared';

export default defineConfig({
  publicDir: false,
  plugins: [vue(vueOptions)],
  resolve: { alias: aliases },
  preview: { host: '127.0.0.1', port: 5237, strictPort: true },
  build: {
    outDir: 'tmp/reply-identity-fixture',
    rollupOptions: {
      input: fileURLToPath(new URL('./index.html', import.meta.url)),
    },
  },
});
