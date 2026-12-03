import type { NextConfig } from "next";

const API_URL = process.env.API_URL ?? "http://127.0.0.1:8000";
const PRODUCTION = process.env.NODE_ENV === "production";
// Les directives HSTS et « upgrade-insecure-requests » cassent une application
// servie en HTTP simple (Docker local). Elles ne sont activées que lorsque
// l'application est réellement derrière un reverse proxy TLS.
const HTTPS = process.env.HTTPS_ENABLED === "true";

/**
 * En-têtes appliqués à toutes les pages.
 *
 * La CSP est posée par `src/middleware.ts` car elle dépend d'un nonce en
 * production. HSTS n'est envoyé qu'en production ET derrière HTTPS
 * (`HTTPS_ENABLED=true`) : en HTTP simple, il n'aurait aucun effet utile et
 * pourrait bloquer l'accès local.
 */
const enTetesSecurite = [
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Referrer-Policy", value: "no-referrer" },
  { key: "X-DNS-Prefetch-Control", value: "off" },
  { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
  { key: "Cross-Origin-Resource-Policy", value: "same-origin" },
  {
    key: "Permissions-Policy",
    value:
      "accelerometer=(), camera=(), geolocation=(), microphone=(), payment=(), usb=()",
  },
  ...(PRODUCTION && HTTPS
    ? [
        {
          key: "Strict-Transport-Security",
          value: "max-age=63072000; includeSubDomains",
        },
      ]
    : []),
];

const nextConfig: NextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  // Build autonome pour l'image Docker : `node server.js` suffit.
  output: "standalone",
  // L'interface et l'API restent en même origine : cookies et CSRF sans CORS.
  async rewrites() {
    return [{ source: "/api/:path*", destination: `${API_URL}/api/:path*` }];
  },
  async headers() {
    return [{ source: "/:path*", headers: enTetesSecurite }];
  },
};

export default nextConfig;
