import react from '@vitejs/plugin-react';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  plugins: [react()],
  // Figtree is shared with the app (../assets/fonts); allow the dev server to read it.
  server: { port: 5175, fs: { allow: ['..'] } },
  build: { sourcemap: false, chunkSizeWarningLimit: 1200 },
  test: { environment: 'node', include: ['src/**/*.test.ts'] },
});
