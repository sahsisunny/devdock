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
    { media: "(prefers-color-scheme: light)", color: "#f8fafc" },
    { media: "(prefers-color-scheme: dark)", color: "#060b16" },
  ],
  width: "device-width",
  initialScale: 1,
};

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: "DevDock — Developer Workspace & Project Command Center for macOS, Windows & Linux",
    template: "%s | DevDock",
  },
  description:
    "Local-first developer workspace organizer. Native Swift 6 & SwiftUI on macOS with on-device Apple Intelligence, plus cross-platform Electron builds for Windows and Linux.",
  keywords: [
    "DevDock",
    "developer workspace manager",
    "macOS developer tool",
    "Linux project launcher",
    "Windows project manager",
    "code-workspace manager",
    "multi-account GitHub switcher",
    "IDE launcher",
    "Sunny Sahsi",
  ],
  authors: [{ name: "Sunny Sahsi", url: REPO_LINKS.developerSite }],
  creator: "Sunny Sahsi",
  publisher: "Sunny Sahsi",
  alternates: {
    canonical: "/",
  },
  icons: {
    icon: [
      { url: "/favicon.ico", sizes: "any" },
      { url: "/favicon-32x32.png", sizes: "32x32", type: "image/png" },
      { url: "/favicon-16x16.png", sizes: "16x16", type: "image/png" },
    ],
    shortcut: [{ url: "/favicon.ico" }],
    apple: [{ url: "/apple-touch-icon.png", sizes: "180x180", type: "image/png" }],
  },
  openGraph: {
    type: "website",
    locale: "en_US",
    url: SITE_URL,
    siteName: "DevDock",
    title: "DevDock — Developer Workspace & Project Command Center",
    description:
      "Organize local projects, .code-workspace files, GitHub accounts, and IDEs into clean Profiles across macOS, Windows, and Linux.",
    images: [
      {
        url: "/screenshots/devdock-overview.png",
        width: 1440,
        height: 900,
        alt: "DevDock Workspace Overview",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "DevDock — Developer Workspace & Project Command Center",
    description:
      "Native macOS (Swift) + cross-platform Windows & Linux desktop app for organizing local projects, .code-workspace files, GitHub accounts, and IDEs.",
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
      <body>
        <a href="#main-content" className="skip-link visually-hidden">
          Skip to main content
        </a>
        {children}
      </body>
    </html>
  );
}
