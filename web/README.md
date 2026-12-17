# DevDock Web (Landing & Download Site)

Next.js 15 landing page, interactive OS/distro auto-detection download switcher, `/download` matrix, Privacy Policy, and Terms & Licenses for DevDock.

Release links are fetched dynamically from the latest GitHub Release ([`v1.1.1`](https://github.com/sahsisunny/devdock/releases/tag/v1.1.1)) in [`src/lib/release.ts`](src/lib/release.ts), with complete fallback URLs for all 19 release assets.

## Local Development

```bash
npm ci
npm run dev
```

## Production Build & Netlify Deployment

Root [`../netlify.toml`](../netlify.toml) configures Netlify with `base = "web"`, `command = "npm run build"`, `publish = ".next"`, and `@netlify/plugin-nextjs`.

```bash
npx tsc --noEmit --incremental false
npm run build
```
