import { defineConfig } from 'vite';

export default defineConfig({
  base: './',
  // A flat bundle keeps the Flutter asset declaration simple.
  build: { outDir: 'dist', assetsDir: '', chunkSizeWarningLimit: 900 },
  server: { port: 5173, strictPort: true },
});
