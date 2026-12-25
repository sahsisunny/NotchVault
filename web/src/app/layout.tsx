import type { Metadata, Viewport } from "next";
import { Inter, JetBrains_Mono } from "next/font/google";
import "./globals.css";
import { MotionProvider } from "@/components/MotionProvider";
import { SiteHeader } from "@/components/SiteHeader";
import { SiteFooter } from "@/components/SiteFooter";
import { VideoProvider } from "@/components/VideoProvider";
import { TrailerOverlay } from "@/components/TrailerOverlay";
import { CREATOR_NAME, CREATOR_URL } from "@/lib/data";
import { SITE_NAME, SITE_TAGLINE, SITE_URL } from "@/lib/seo";

const inter = Inter({
  subsets: ["latin"],
  variable: "--font-inter",
  display: "swap",
  weight: ["400", "500", "600", "700", "800"],
});

const jetbrainsMono = JetBrains_Mono({
  subsets: ["latin"],
  variable: "--font-jetbrains-mono",
  display: "swap",
  weight: ["400", "500", "600", "700"],
});

export const viewport: Viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#F2F6FC" },
    { media: "(prefers-color-scheme: dark)", color: "#0D111A" },
  ],
  width: "device-width",
  initialScale: 1,
};

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: "NotchVault — MacBook Notch Clipboard Manager & Encrypted Secrets Vault",
    template: "%s | NotchVault",
  },
  description: SITE_TAGLINE,
  applicationName: SITE_NAME,
  category: "DeveloperApplication",
  keywords: [
    "macOS clipboard manager",
    "MacBook notch app",
    "encrypted secrets vault",
    "AES-256-GCM clipboard",
    "developer clipboard manager",
    "local-first clipboard macOS",
    "Touch ID secrets vault",
    "JWT decoder macOS",
    "JSON formatter clipboard",
    "SwiftUI clipboard manager",
    "NotchVault",
    "open source macOS app",
  ],
  authors: [{ name: CREATOR_NAME, url: CREATOR_URL }],
  creator: CREATOR_NAME,
  publisher: CREATOR_NAME,
  alternates: {
    canonical: "/",
  },
  openGraph: {
    type: "website",
    locale: "en_US",
    url: SITE_URL,
    siteName: SITE_NAME,
    title: "NotchVault — Everything you copy. Tucked in the notch.",
    description: SITE_TAGLINE,
  },
  twitter: {
    card: "summary_large_image",
    title: "NotchVault — MacBook Notch Clipboard Manager & Vault",
    description: SITE_TAGLINE,
  },
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      "max-snippet": -1,
      "max-image-preview": "large",
      "max-video-preview": -1,
    },
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className={`${inter.variable} ${jetbrainsMono.variable}`}>
      <body className="min-h-screen antialiased bg-[#F2F6FC] text-[#0F172A] selection:bg-[#2563EB]/20 selection:text-[#0F172A]">
        <a
          href="#main-content"
          className="visually-hidden fixed left-3 top-3 z-[100] rounded-lg bg-[#2563EB] px-4 py-2 text-sm font-semibold text-white shadow-lg"
        >
          Skip to main content
        </a>
        <MotionProvider>
          <VideoProvider>
            <SiteHeader />
            <main id="main-content" tabIndex={-1} className="focus:outline-none">
              {children}
            </main>
            <SiteFooter />
            <TrailerOverlay />
          </VideoProvider>
        </MotionProvider>
      </body>
    </html>
  );
}
