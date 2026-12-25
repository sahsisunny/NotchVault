import type { MetadataRoute } from "next";
import { SITE_NAME, SITE_TAGLINE } from "@/lib/seo";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: `${SITE_NAME} — macOS Clipboard Manager & Secrets Vault`,
    short_name: SITE_NAME,
    description: SITE_TAGLINE,
    start_url: "/",
    display: "standalone",
    background_color: "#F2F6FC",
    theme_color: "#2563EB",
    icons: [
      {
        src: "/images/notchvault-icon-256.png",
        sizes: "256x256",
        type: "image/png",
      },
      {
        src: "/images/notchvault-icon-512.png",
        sizes: "512x512",
        type: "image/png",
      },
    ],
  };
}
