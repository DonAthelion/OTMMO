import type { NextConfig } from "next";

// PANEL_BASE_PATH: vacío en local (http://127.0.0.1:3020/). Para publicarlo detrás del Caddy en /ot-admin/
// se compila con PANEL_BASE_PATH=/ot-admin (es de tiempo de compilación en Next). Ver docs/panel/PUBLICAR.md.
const basePath = process.env.PANEL_BASE_PATH || "";

const nextConfig: NextConfig = {
  basePath,
  poweredByHeader: false,
  env: { NEXT_PUBLIC_BASE_PATH: basePath },
  serverExternalPackages: ["mysql2"],
  async headers() {
    return [
      {
        source: "/:path*",
        headers: [
          { key: "X-Frame-Options", value: "DENY" },
          { key: "X-Content-Type-Options", value: "nosniff" },
          { key: "Referrer-Policy", value: "same-origin" },
        ],
      },
    ];
  },
};

export default nextConfig;
