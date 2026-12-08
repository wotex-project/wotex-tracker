import { rmSync } from "node:fs"
import { createRequire } from "node:module"
import { dirname, resolve } from "node:path"
import { svelte } from "@sveltejs/vite-plugin-svelte"
import { defineConfig, normalizePath, transformWithOxc } from "vite"

const mapLibrePackage = dirname(createRequire(import.meta.url).resolve("maplibre-gl/package.json"))
const mapLibreSource = normalizePath(resolve(mapLibrePackage, "src"))

export default defineConfig({
  resolve: { alias: [
    { find: "$lib", replacement: resolve(import.meta.dirname, "assets") },
    { find: /^maplibre-gl$/, replacement: `${mapLibreSource}/index.ts` },
  ] },
  base: "/assets/",
  plugins: [
    svelte(),
    {
      name: "maplibre-source-transform",
      enforce: "pre",
      transform(code, id) {
        if (!id.startsWith(`${mapLibreSource}/`) || !id.endsWith(".ts")) return

        // Match MapLibre's useDefineForClassFields setting for its generated arrays.
        return transformWithOxc(code, id, {
          assumptions: { setPublicClassFields: true },
          typescript: { removeClassFieldsWithoutInitializer: true },
        })
      },
    },
    { name: "clean-tracker-build", buildStart() { rmSync(resolve(import.meta.dirname, "priv/static/built"), { recursive: true, force: true }) } },
  ],
  worker: { rollupOptions: { output: { entryFileNames: "built/[name]-[hash].js", chunkFileNames: "built/[name]-[hash].js" } } },
  build: {
    outDir: "priv/static",
    emptyOutDir: false,
    manifest: true,
    sourcemap: false,
    rollupOptions: {
      input: { app: resolve(import.meta.dirname, "assets/app.js") },
      output: {
        strictExecutionOrder: true,
        codeSplitting: {
          groups: [{ name: "maplibre", test: /[/\\]maplibre-gl[/\\]src[/\\]/, minSize: 192_000, maxSize: 1_000_000 }],
        },
        entryFileNames: "built/tracker-[hash].js",
        chunkFileNames: "built/[name]-[hash].js",
        assetFileNames: "built/tracker-[hash][extname]",
      },
    },
  },
})
