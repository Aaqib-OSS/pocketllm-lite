import type { NextConfig } from "next";

const isDev = process.env.NODE_ENV === "development";

/**
 * Content Security Policy for the website. Static assets, fonts, and video are
 * served from this origin; Google Analytics 4 (G-ZPF8FCZX7D) is permitted via
 * googletagmanager.com and google-analytics.com, and /api/hf calls Hugging Face
 * server-side. 'unsafe-inline' is needed for Next's inline bootstrap, GA4
 * config, and the theme script; 'unsafe-eval' only in development.
 */
const csp = [
  "default-src 'self'",
  `script-src 'self' 'unsafe-inline' https://www.googletagmanager.com${isDev ? " 'unsafe-eval'" : ""}`,
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' blob: data: https://www.google-analytics.com https://www.googletagmanager.com",
  "media-src 'self'",
  "font-src 'self'",
  `connect-src 'self' https://www.google-analytics.com https://*.google-analytics.com https://*.analytics.google.com https://www.googletagmanager.com${isDev ? " ws:" : ""}`,
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'self'",
  "frame-ancestors 'none'",
  "worker-src 'self' blob:",
  "manifest-src 'self'",
  ...(isDev ? [] : ["upgrade-insecure-requests"]),
].join("; ");

const securityHeaders = [
  { key: "Content-Security-Policy", value: csp },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  {
    key: "Permissions-Policy",
    value:
      "camera=(), microphone=(), geolocation=(), payment=(), usb=(), interest-cohort=()",
  },
  { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
  {
    key: "Strict-Transport-Security",
    value: "max-age=63072000; includeSubDomains; preload",
  },
];

const nextConfig: NextConfig = {
  output: "standalone",
  reactStrictMode: false,
  poweredByHeader: false,
  async headers() {
    return [
      { source: "/(.*)", headers: securityHeaders },
      {
        // Pictures and videos. A changed one needs a new file name.
        source: "/:path*.(png|jpg|jpeg|webp|avif|svg|gif|mp4|webm)",
        headers: [
          {
            key: "Cache-Control",
            value: "public, max-age=2592000, stale-while-revalidate=86400",
          },
        ],
      },
    ];
  },
  async redirects() {
    return [
      {
        // The app was renamed to Blorple on 2026-12-02; the old Vercel
        // domain keeps working and lands on the new one.
        source: "/:path*",
        has: [{ type: "host", value: "pocketllm-lite.vercel.app" }],
        destination: "https://www.blorple.app/:path*",
        permanent: true,
      },
      {
        source: "/compare/pocketllm-vs-:slug",
        destination: "/compare/blorple-vs-:slug",
        permanent: true,
      },
      {
        source: "/releases",
        destination: "/download",
        permanent: true,
      },
      {
        source: "/downloads",
        destination: "/download",
        permanent: true,
      },
      {
        source: "/compare/pocketllm-lite-vs-pocketpal-ai",
        destination: "/compare/blorple-vs-pocketpal-ai",
        permanent: true,
      },
      {
        source: "/compare/pocketllm-lite-vs-mlc-chat",
        destination: "/compare/blorple-vs-mlc-llm",
        permanent: true,
      },
      {
        source: "/compare/pocketllm-lite-vs-ollama-termux",
        destination: "/compare/blorple-vs-ollama",
        permanent: true,
      },
      {
        source: "/compare/pocketllm-lite-vs-pocket-llm",
        destination: "/compare/blorple-vs-pocket-llm",
        permanent: true,
      },
      {
        source: "/privacy-policy",
        destination: "/privacy",
        permanent: true,
      },
      {
        source: "/terms-of-service",
        destination: "/terms",
        permanent: true,
      },
      {
        source: "/tos",
        destination: "/terms",
        permanent: true,
      },
    ];
  },
};

export default nextConfig;
