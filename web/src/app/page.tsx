import { HeroNotchStage } from "@/components/HeroNotchStage";
import { VideoShowcaseSection } from "@/components/VideoShowcaseSection";
import { NotchStudioSection } from "@/components/NotchStudioSection";
import { VaultSection } from "@/components/VaultSection";
import { InspectorSection } from "@/components/InspectorSection";
import { TextPolishSection } from "@/components/TextPolishSection";
import { ParticleVanishSection } from "@/components/ParticleVanishSection";
import { WorkspaceSection } from "@/components/WorkspaceSection";
import { SystemCraftSection } from "@/components/SystemCraftSection";
import { DownloadSection } from "@/components/DownloadSection";
import { FaqSection } from "@/components/FaqSection";
import { ContactSection } from "@/components/ContactSection";
import { getLatestRelease } from "@/lib/github-release";
import {
  buildFaqJsonLd,
  buildSoftwareJsonLd,
  buildVideosJsonLd,
  buildWebsiteJsonLd,
} from "@/lib/seo";

export default async function HomePage() {
  const release = await getLatestRelease();
  const softwareSchema = buildSoftwareJsonLd(release);
  const faqSchema = buildFaqJsonLd();
  const websiteSchema = buildWebsiteJsonLd();
  const videoSchemas = buildVideosJsonLd();

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify([
            softwareSchema,
            websiteSchema,
            faqSchema,
            ...videoSchemas,
          ]),
        }}
      />

      <HeroNotchStage version={release.version} isLiveRelease={release.isLive} />

      <div className="below-fold-section">
        <VideoShowcaseSection />
      </div>

      <div className="below-fold-section">
        <NotchStudioSection />
      </div>

      <div className="below-fold-section">
        <VaultSection />
      </div>

      <div className="below-fold-section">
        <InspectorSection version={release.version} />
      </div>

      <div className="below-fold-section">
        <TextPolishSection />
      </div>

      <div className="below-fold-section">
        <ParticleVanishSection />
      </div>

      <div className="below-fold-section">
        <WorkspaceSection />
      </div>

      <div className="below-fold-section">
        <SystemCraftSection />
      </div>

      <div className="below-fold-section">
        <DownloadSection release={release} />
      </div>

      <div className="below-fold-section">
        <FaqSection />
      </div>

      <div className="below-fold-section">
        <ContactSection />
      </div>
    </>
  );
}
