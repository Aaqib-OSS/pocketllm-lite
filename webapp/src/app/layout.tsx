import type { Metadata, Viewport } from "next";
import Script from "next/script";
import "./globals.css";
import "../features/site/site.css";
import {
  Caveat,
  Inter,
  Instrument_Serif,
  JetBrains_Mono,
  Manrope,
  Outfit,
} from "next/font/google";
import { ThemeProvider } from "next-themes";
import { Analytics } from "@vercel/analytics/next";
import { SpeedInsights } from "@vercel/speed-insights/next";
import { Toaster } from "@/components/ui/toaster";
import { SiteHeader } from "@/features/site/chrome";
import { SiteFooter } from "@/features/site/site-footer";
import { SiteEffects } from "@/features/site/site-effects";
import { JsonLd, siteGraph } from "@/features/site/structured-data";
import { SITE_NAME, SITE_URL, SITE_TAGLINE } from "@/features/site/config";

/**
 * Fonts are downloaded at build time and served from this origin, so visitors
 * never contact Google Fonts. Only the two families of the public pages are
 * preloaded; the others load when a page uses them. The CSS variables are consumed in globals.css.
 */
const inter = Inter({
  subsets: ["latin"],
  display: "swap",
  variable: "--ff-inter",
});
const outfit = Outfit({
  subsets: ["latin"],
  display: "swap",
  variable: "--ff-outfit",
  preload: false,
});
const jetbrainsMono = JetBrains_Mono({
  subsets: ["latin"],
  display: "swap",
  variable: "--ff-jetbrains-mono",
  preload: false,
});
const manrope = Manrope({
  subsets: ["latin"],
  display: "swap",
  variable: "--ff-manrope",
  preload: false,
});
const instrumentSerif = Instrument_Serif({
  subsets: ["latin"],
  weight: "400",
  style: ["normal", "italic"],
  display: "swap",
  variable: "--ff-instrument-serif",
});
const caveat = Caveat({
  subsets: ["latin"],
  display: "swap",
  variable: "--ff-caveat",
  preload: false,
});

const fontVariables = [
  inter,
  outfit,
  jetbrainsMono,
  manrope,
  instrumentSerif,
  caveat,
]
  .map((font) => font.variable)
  .join(" ");

const rawGaId = (process.env.NEXT_PUBLIC_GA_ID ?? "G-ZPF8FCZX7D").trim();
const GA_MEASUREMENT_ID =
  rawGaId && rawGaId.toLowerCase() !== "off" ? rawGaId : "";

/**
 * Root layout for Blorple.
 *
 * The marketing site is server rendered: every page has its own route,
 * metadata and canonical URL, and the interactive pieces (the header menu,
 * hero canvas, release search, docs scroll spy) are small client islands.
 *
 * `JsonLd` in the body describes the app, the project and the website once.
 * Pages add their own breadcrumb, FAQ or article nodes.
 */
export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: `${SITE_NAME}: Offline AI Chat for Android (formerly PocketLLM Lite)`,
    template: `%s · ${SITE_NAME}`,
  },
  description:
    "Free, open-source offline AI chat for Android. Run GGUF or LiteRT-LM models on your phone, or connect Ollama. No account. Formerly PocketLLM Lite.",
  keywords: [
    "Blorple",
    "Blorple app",
    "PocketLLM Lite",
    "offline AI chat app Android",
    "AI chat without internet",
    "run local LLM on Android",
    "private AI chat no account",
    "local ChatGPT alternative Android",
    "GGUF model Android app",
    "LiteRT-LM Android",
    "llama.cpp Android",
    "Ollama Android client",
    "local RAG PDF Android",
    "open source AI chat Android",
  ],
  authors: [{ name: "Blorple contributors" }],
  creator: "Blorple contributors",
  manifest: "/manifest.json",
  verification: {
    other: {
      "msvalidate.01": "AA04226B656D3072326DEAA267A13148",
      "trustpilot-one-time-domain-verification-id":
        "0f0aa214-4584-46c1-8b05-f439eb5ace0f",
    },
  },
  icons: {
    icon: [
      { url: "/favicon.ico", sizes: "48x48" },
      { url: "/blorple-32.png", type: "image/png", sizes: "32x32" },
      { url: "/blorple-192.png", type: "image/png", sizes: "192x192" },
    ],
    apple: "/apple-touch-icon.png",
  },
  formatDetection: { telephone: false, email: false, address: false },
  openGraph: {
    title: `${SITE_NAME}: Offline AI Chat for Android (formerly PocketLLM Lite)`,
    description: SITE_TAGLINE,
    type: "website",
    url: SITE_URL,
    siteName: SITE_NAME,
    locale: "en_US",
    images: [
      {
        url: "/blorple-og.png",
        width: 1200,
        height: 630,
        alt: "blorple: Private, offline AI chat for Android.",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: `${SITE_NAME}: Offline AI Chat for Android (formerly PocketLLM Lite)`,
    description: SITE_TAGLINE,
    images: ["/blorple-og.png"],
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#FAFAFA" },
    { media: "(prefers-color-scheme: dark)", color: "#FAFAFA" },
  ],
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" suppressHydrationWarning className={fontVariables}>
      <body className="antialiased bg-background text-foreground min-h-screen">
        <ThemeProvider
          attribute="class"
          defaultTheme="system"
          enableSystem
          disableTransitionOnChange
        >
          <div className="site">
            <a className="skip-link" href="#main">
              Skip to content
            </a>
            <SiteHeader />
            <main id="main" tabIndex={-1}>
              {children}
            </main>
            <SiteFooter />
          </div>
          <SiteEffects />
          <Toaster />
        </ThemeProvider>
        <JsonLd data={siteGraph()} />
        {/* Google Analytics 4 (gtag.js) + Vercel Web Analytics + Speed Insights.
            Allows GA4 measurement (G-ZPF8FCZX7D) alongside first-party Vercel
            beacons (/_vercel/...). */}
        {GA_MEASUREMENT_ID ? (
          <>
            <Script
              src={`https://www.googletagmanager.com/gtag/js?id=${encodeURIComponent(
                GA_MEASUREMENT_ID
              )}`}
              strategy="afterInteractive"
            />
            <Script id="google-analytics" strategy="afterInteractive">
              {`window.dataLayer = window.dataLayer || [];
function gtag(){dataLayer.push(arguments);}
gtag('js', new Date());
gtag('config', '${GA_MEASUREMENT_ID}');`}
            </Script>
          </>
        ) : null}
        <Analytics />
        <SpeedInsights />
      </body>
    </html>
  );
}
