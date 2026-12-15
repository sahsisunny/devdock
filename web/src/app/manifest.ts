import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "DevDock — macOS Developer Workspace & Project Command Center",
    short_name: "DevDock",
    description:
      "Organize local projects, .code-workspace files, multi-account GitHub, and IDEs into clean Profiles on macOS.",
    start_url: "/",
    display: "standalone",
    background_color: "#090b10",
    theme_color: "#2563eb",
    icons: [
      {
        src: "/icon.png",
        sizes: "1024x1024",
        type: "image/png",
      },
    ],
  };
}
