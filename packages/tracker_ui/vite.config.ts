import { rmSync } from "node:fs"
import { resolve } from "node:path"
import { svelte } from "@sveltejs/vite-plugin-svelte"
import { defineConfig } from "vite"

export default defineConfig({
  resolve: { alias: { $lib: resolve(import.meta.dirname, "assets") } },
  base: "/assets/",
  plugins: [svelte(), { name: "clean-tracker-build", buildStart() { rmSync(resolve(import.meta.dirname, "priv/static/built"), { recursive: true, force: true }) } }],
  worker: { rollupOptions: { output: { entryFileNames: "built/[name]-[hash].js", chunkFileNames: "built/[name]-[hash].js" } } },
  build: {
    outDir: "priv/static",
    emptyOutDir: false,
    manifest: true,
    sourcemap: false,
    rollupOptions: {
      input: { app: resolve(import.meta.dirname, "assets/app.js") },
      output: {
        entryFileNames: "built/tracker-[hash].js",
        chunkFileNames: "built/[name]-[hash].js",
        assetFileNames: "built/tracker-[hash][extname]",
      },
    },
  },
})
