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
  applicationName: "DevDock",
  category: "Developer Tools",
  title: {
    default: "DevDock — Developer Workspace & Project Command Center for macOS, Windows & Linux",
    template: "%s | DevDock",
  },
  description:
    "Organize local projects, .code-workspace files, multi-account GitHub repos, GitHub Actions, interactive notes, and IDEs into clean Profiles. Local-first Swift 6 app on macOS with Menu Bar Status Widget and Apple Intelligence, plus Windows & Linux builds.",
  keywords: [
    "DevDock",
    "developer workspace manager",
    "project command center",
    "macOS developer tool",
    "macOS menu bar project launcher",
    "Linux project launcher",
    "Windows project manager",
    "code-workspace manager",
    "multi-account GitHub switcher",
    "GitHub Actions desktop viewer",
    "IDE launcher",
    "Apple Intelligence developer tool",
    "local-first developer app",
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
      "Organize local projects, .code-workspace files, GitHub accounts, GitHub Actions, interactive notes, and IDEs into clean Profiles across macOS, Windows, and Linux.",
    images: [
      {
        url: "/og-image.png",
        width: 1200,
        height: 630,
        type: "image/png",
        alt: "DevDock — Developer Workspace & Project Command Center for macOS, Windows & Linux",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    creator: "@sahsisunny",
    title: "DevDock — Developer Workspace & Project Command Center",
    description:
      "Local-first macOS (Swift 6) + Windows & Linux desktop app for organizing projects, .code-workspace files, GitHub accounts, Actions, notes, and IDEs.",
    images: [
      {
        url: "/og-image.png",
        width: 1200,
        height: 630,
        alt: "DevDock — Developer Workspace & Project Command Center for macOS, Windows & Linux",
      },
    ],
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
