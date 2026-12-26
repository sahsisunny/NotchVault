import {
  APP_VERSION,
  CREATOR_NAME,
  CREATOR_URL,
  FAQ_ITEMS,
  GITHUB_URL,
  RELEASE_DATE,
  REPO_URL,
  WALKTHROUGH_YOUTUBE_URL,
  getWalkthroughEmbedUrl,
} from "./data";

import type { ReleaseInfo } from "./release-types";

export const SITE_URL =
  process.env.NEXT_PUBLIC_SITE_URL?.replace(/\/$/, "") ||
  "https://notchvault.sunnysahsi.com";

export const SITE_NAME = "NotchVault";
export const SITE_TAGLINE =
  "Local-first macOS clipboard manager & AES-256-GCM secrets vault tucked inside the MacBook notch.";

export function buildSoftwareJsonLd(release?: ReleaseInfo) {
  const version = release?.version || APP_VERSION;
  const datePublished = release?.publishedAt?.slice(0, 10) || RELEASE_DATE;
  const downloadUrl =
    release?.primaryAsset?.downloadUrl || release?.releaseUrl || REPO_URL;

  return {
    "@context": "https://schema.org",
    "@type": "SoftwareApplication",
    name: SITE_NAME,
    applicationCategory: "DeveloperApplication",
    applicationSubCategory: "Clipboard Manager",
    operatingSystem: "macOS 14.0+",
    softwareVersion: version,
    datePublished,
    description: SITE_TAGLINE,
    url: SITE_URL,
    downloadUrl,
    sameAs: [REPO_URL],
    license: "https://opensource.org/licenses/MIT",
    isAccessibleForFree: true,
    offers: {
      "@type": "Offer",
      price: "0",
      priceCurrency: "USD",
    },
    author: {
      "@type": "Person",
      name: CREATOR_NAME,
      url: CREATOR_URL,
      sameAs: [GITHUB_URL],
    },
    image: `${SITE_URL}/images/notchvault-icon-512.png`,
    screenshot: `${SITE_URL}/opengraph-image`,
    featureList: [
      "MacBook Notch shelf with 5 dimension presets and independent Light/Dark themes",
      "AES-256-GCM encrypted Secrets Vault backed by macOS Keychain and Touch ID",
      "40+ auto-detected API key provider brand icons",
      "19 automatically classified content types",
      "Type-aware inspector with JSON tree, TypeScript/Swift model generation, JWT decoding, URL tracking stripper, QR codes, Color WCAG contrast, Vision OCR, and PDF previews",
      "Optional copy capture, notch opening, and deletion animations (None by default) in a dedicated Animations tab",
      "In-app auto-updater backed by GitHub Releases with SHA-256 verification and readable release notes",
      "18 on-device intelligence actions with zero cloud uploads",
      "Customizable global shortcuts with high-contrast keycaps plus duplicate and macOS conflict detection",
      "Optional type-based macOS sound cues (off by default)",
      "Zero third-party dependencies, built natively in Swift 6",
    ],
  };
}

export function buildFaqJsonLd() {
  return {
    "@context": "https://schema.org",
    "@type": "FAQPage",
    mainEntity: FAQ_ITEMS.map((item) => ({
      "@type": "Question",
      name: item.q,
      acceptedAnswer: {
        "@type": "Answer",
        text: item.a,
      },
    })),
  };
}

export function buildWebsiteJsonLd() {
  return {
    "@context": "https://schema.org",
    "@type": "WebSite",
    name: SITE_NAME,
    url: SITE_URL,
    description: SITE_TAGLINE,
    publisher: {
      "@type": "Person",
      name: CREATOR_NAME,
      url: CREATOR_URL,
    },
  };
}

export function buildVideosJsonLd() {
  const uploadDate = `${RELEASE_DATE}T00:00:00Z`;
  return [
    {
      "@context": "https://schema.org",
      "@type": "VideoObject",
      name: "NotchVault Launch Trailer",
      description:
        "71-second launch trailer showcasing the MacBook notch clipboard shelf, Aurora & Contour capture FX, AES-256-GCM Secrets Vault with Touch ID, Type-Aware Inspector, and Particle Vanish.",
      thumbnailUrl: `${SITE_URL}/videos/trailer-poster.jpg`,
      contentUrl: `${SITE_URL}/videos/notchvault-trailer.mp4`,
      uploadDate,
      duration: "PT1M11S",
    },
    {
      "@context": "https://schema.org",
      "@type": "VideoObject",
      name: "NotchVault Detailed Feature Walkthrough",
      description:
        "4-minute narrated walkthrough covering every NotchVault v1.0.0 feature with sample data: notch presets, 5 opening physics, 4 capture FX, AES-256-GCM Vault, 19 content types, OCR, Particle Vanish, Quick Popup, Workspace profiles, shortcuts, and sound cues.",
      thumbnailUrl: `${SITE_URL}/videos/detailed-poster.jpg`,
      contentUrl: WALKTHROUGH_YOUTUBE_URL,
      embedUrl: getWalkthroughEmbedUrl(),
      uploadDate,
      duration: "PT4M32S",
    },
  ];
}
