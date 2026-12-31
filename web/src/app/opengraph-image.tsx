import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ImageResponse } from "next/og";
import { getLatestRelease } from "@/lib/github-release";

export const alt =
  "NotchVault — Local-first macOS clipboard manager and AES-256-GCM secrets vault tucked inside the MacBook notch";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default async function OpenGraphImage() {
  const release = await getLatestRelease();
  const iconBuffer = readFileSync(
    join(process.cwd(), "public", "images", "notchvault-icon-128.png")
  );
  const iconDataUrl = `data:image/png;base64,${iconBuffer.toString("base64")}`;

  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "space-between",
          background:
            "radial-gradient(circle at 50% 0%, #DBEAFE 0%, #F2F6FC 50%, #E6EEF9 100%)",
          color: "#0F172A",
          fontFamily: "system-ui, -apple-system, sans-serif",
          padding: "0 64px 36px",
        }}
      >
        {/* Hardware MacBook Notch silhouette flush with top */}
        <div
          style={{
            display: "flex",
            alignItems: "flex-start",
            justifyContent: "center",
          }}
        >
          <svg width="16" height="16" viewBox="0 0 12 12" fill="none">
            <path d="M12 0H0C6.627 0 12 5.373 12 12V0Z" fill="#000000" />
          </svg>
          <div
            style={{
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              width: 360,
              height: 54,
              background: "#000000",
              borderBottomLeftRadius: 24,
              borderBottomRightRadius: 24,
              padding: "0 24px",
              boxShadow: "0 18px 36px rgba(15, 23, 42, 0.28)",
            }}
          >
            {/* Real NotchVault icon inside the notch */}
            <img
              src={iconDataUrl}
              alt=""
              width={26}
              height={26}
              style={{ borderRadius: 6 }}
            />
            <div
              style={{
                width: 11,
                height: 11,
                borderRadius: 999,
                background: "#181B22",
                border: "2px solid #2A3241",
                display: "flex",
              }}
            />
            <div
              style={{
                padding: "3px 10px",
                borderRadius: 999,
                background: "rgba(255,255,255,0.16)",
                color: "#FFFFFF",
                fontSize: 13,
                fontWeight: 700,
                display: "flex",
              }}
            >
              14
            </div>
          </div>
          <svg width="16" height="16" viewBox="0 0 12 12" fill="none">
            <path d="M0 0H12C5.373 0 0 5.373 0 12V0Z" fill="#000000" />
          </svg>
        </div>

        {/* Center Hero Composition */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            textAlign: "center",
            gap: 14,
          }}
        >
          <img
            src={iconDataUrl}
            alt=""
            width={82}
            height={82}
            style={{
              filter: "drop-shadow(0 16px 24px rgba(37, 99, 235, 0.26))",
            }}
          />

          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: 8,
              padding: "6px 16px",
              borderRadius: 999,
              background: "rgba(255, 255, 255, 0.9)",
              border: "1px solid rgba(37, 99, 235, 0.22)",
              color: "#1D4ED8",
              fontSize: 16,
              fontWeight: 700,
            }}
          >
            NotchVault {release.tagName} · Native Swift 6 · macOS 14+
          </div>

          <div
            style={{
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              fontSize: 70,
              fontWeight: 800,
              lineHeight: 1.06,
              color: "#0F172A",
            }}
          >
            <span>Everything you copy.</span>
            <span style={{ color: "#2563EB" }}>Tucked in the notch.</span>
          </div>

          <div
            style={{
              fontSize: 23,
              color: "#475569",
              maxWidth: 960,
              lineHeight: 1.3,
              marginTop: 2,
            }}
          >
            Local-first clipboard manager &amp; AES-256-GCM secrets vault.
          </div>
        </div>

        {/* Bottom Specs + Domain */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 14,
          }}
        >
          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: 12,
            }}
          >
            {[
              "AES-256-GCM Vault",
              "Touch ID Reveal",
              "19 Formats",
              "On-Device AI",
              "MIT Open Source",
            ].map((pill) => (
              <div
                key={pill}
                style={{
                  display: "flex",
                  padding: "8px 18px",
                  borderRadius: 999,
                  background: "#FFFFFF",
                  border: "1px solid #CBD5E1",
                  color: "#1E293B",
                  fontSize: 15,
                  fontWeight: 600,
                  boxShadow: "0 4px 12px rgba(15, 23, 42, 0.06)",
                }}
              >
                {pill}
              </div>
            ))}
          </div>

          <div
            style={{
              fontSize: 16,
              fontWeight: 600,
              color: "#64748B",
            }}
          >
            notchvault.sunnysahsi.com
          </div>
        </div>
      </div>
    ),
    { ...size }
  );
}
