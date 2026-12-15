import type { Metadata, Viewport } from "next";
import { Plus_Jakarta_Sans, JetBrains_Mono } from "next/font/google";
import "./globals.css";
import { REPO_LINKS, SITE_URL } from "@/lib/release";

const sans = Plus_Jakarta_Sans({
  subsets: ["latin"],
  variable: "--font-sans",
  display: "swap",
});

const mono = JetBrains_Mono({
  subsets: ["latin"],
  variable: "--font-mono",
  display: "swap",
});

export const viewport: Viewport = {
  colorScheme: "light dark",
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#f7f8fb" },
    { media: "(prefers-color-scheme: dark)", color: "#090b10" },
  ],
  width: "device-width",
  initialScale: 1,
};

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: "DevDock — macOS Developer Workspace & Project Command Center",
    template: "%s | DevDock",
  },
  description:
    "Native macOS workspace organizer built with Swift 6, SwiftUI, SQLite, and on-device Apple Intelligence. Manage local projects, .code-workspace files, multi-account GitHub, and IDEs without touching your code.",
  keywords: [
    "DevDock",
    "macOS developer tool",
    "project manager for macOS",
    "SwiftUI developer app",
    "code-workspace manager",
    "multi-account GitHub switcher",
    "Apple Intelligence developer tool",
    "IDE launcher macOS",
    "Sunny Sahsi",
  ],
  authors: [{ name: "Sunny Sahsi", url: REPO_LINKS.developerSite }],
  creator: "Sunny Sahsi",
  publisher: "Sunny Sahsi",
  alternates: {
    canonical: "/",
  },
  icons: {
    icon: [{ url: "/icon.png", type: "image/png" }],
    apple: [{ url: "/icon.png", type: "image/png" }],
  },
  openGraph: {
    type: "website",
    locale: "en_US",
    url: SITE_URL,
    siteName: "DevDock",
    title: "DevDock — macOS Developer Workspace & Project Command Center",
    description:
      "Organize local projects, .code-workspace files, GitHub accounts, and IDEs into clean Profiles — 100% local-first with on-device Apple Intelligence.",
    images: [
      {
        url: "/screenshots/devdock-overview.png",
        width: 1440,
        height: 900,
        alt: "DevDock macOS Workspace Overview",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "DevDock — macOS Developer Workspace & Project Command Center",
    description:
      "Native macOS app for organizing local projects, .code-workspace files, multi-account GitHub, and IDEs.",
    images: ["/screenshots/devdock-overview.png"],
  },
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      "max-image-preview": "large",
      "max-snippet": -1,
      "max-video-preview": -1,
    },
  },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${sans.variable} ${mono.variable}`}>
      <body>{children}</body>
    </html>
  );
}
