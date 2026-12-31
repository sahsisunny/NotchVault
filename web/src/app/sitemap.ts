import type { MetadataRoute } from "next";
import { RELEASE_DATE } from "@/lib/data";
import { getLatestRelease } from "@/lib/github-release";
import { SITE_URL } from "@/lib/seo";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const release = await getLatestRelease();
  const lastModified = release.publishedAt
    ? new Date(release.publishedAt)
    : new Date(`${RELEASE_DATE}T00:00:00Z`);
  return [
    {
      url: SITE_URL,
      lastModified,
      changeFrequency: "weekly",
      priority: 1.0,
    },
    {
      url: `${SITE_URL}/security`,
      lastModified,
      changeFrequency: "monthly",
      priority: 0.85,
    },
    {
      url: `${SITE_URL}/privacy`,
      lastModified,
      changeFrequency: "monthly",
      priority: 0.8,
    },
    {
      url: `${SITE_URL}/terms`,
      lastModified,
      changeFrequency: "monthly",
      priority: 0.75,
    },
    {
      url: `${SITE_URL}/changelog`,
      lastModified,
      changeFrequency: "monthly",
      priority: 0.7,
    },
  ];
}
