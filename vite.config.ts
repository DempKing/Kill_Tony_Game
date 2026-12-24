import { defineConfig } from 'vite';

// Relative base so the same build works on GitHub Pages, itch.io or a desktop wrapper.
export default defineConfig({
  base: './',
  build: { target: 'es2020', assetsInlineLimit: 0 },
});
