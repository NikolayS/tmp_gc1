import { defineConfig } from "vite";

// Static-site build. Output goes to dist/ as plain HTML/CSS/JS — no server runtime.
export default defineConfig({
  base: "./",
  build: {
    outDir: "dist",
    assetsDir: "assets",
    target: "es2022",
    cssCodeSplit: false,
  },
});
