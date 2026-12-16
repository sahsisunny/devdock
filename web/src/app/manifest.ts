import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "DevDock — Developer Workspace & Project Command Center",
    short_name: "DevDock",
    description:
      "Organize local projects, .code-workspace files, multi-account GitHub repositories, and IDEs into clean Profiles across macOS, Windows, and Linux.",
    start_url: "/",
    display: "standalone",
    background_color: "#090b10",
    theme_color: "#2563eb",
    icons: [
      {
        src: "/icon-192.png",
        sizes: "192x192",
        type: "image/png",
      },
      {
        src: "/icon-512.png",
        sizes: "512x512",
        type: "image/png",
      },
      {
        src: "/icon.png",
        sizes: "1024x1024",
        type: "image/png",
      },
    ],
  };
}
