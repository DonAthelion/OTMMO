import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { resolve } from "node:path";

export default defineConfig({
  plugins: [react()],
  clearScreen: false,
  server: { port: 1430, strictPort: true, watch: { ignored: ["**/src-tauri/**"] } },
  // dos páginas: el launcher y la ventanita del tocadiscos (src-tauri/src/tocadiscos.rs)
  build: { rollupOptions: { input: { main: resolve(__dirname, "index.html"), tocadiscos: resolve(__dirname, "tocadiscos.html") } } },
});
