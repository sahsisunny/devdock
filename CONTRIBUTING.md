# Contributing to DevDock

Thanks for your interest in contributing to DevDock! Whether it's a bug report, documentation tweak, or feature PR across macOS, Windows, Linux, or the landing site, contributions are welcome.

## Development Setup

### macOS App (Swift 6 / macOS 14+)
```bash
swift build
swift test
./scripts/build-app.sh debug
```

### Windows & Linux Desktop App (Electron / Node.js 22+)
```bash
cd electron
npm ci
npm run build        # runs TypeScript check + Vite build
npm run start        # launches Electron dev app
```

### Web Landing & Download Site (Next.js 15 / Node.js 22+)
```bash
cd web
npm ci
npx tsc --noEmit --incremental false
npm run build
npm run dev
```

## Pull Request Guidelines

- Keep PRs focused and scoped to one area where possible.
- Run the relevant checks above before opening a PR (`ci.yml` runs all three targets automatically).
- Keep shared defaults and app copy aligned in `Resources/app-copy.json` when updating metadata or links.
- Never commit secrets, personal paths, build artifacts (`dist/`, `electron/release/`, `web/.next/`), or unverified binaries.

## Reporting Bugs & Ideas

- Open a [Bug Report](https://github.com/sahsisunny/devdock/issues/new?template=bug_report.yml) with your OS, DevDock version, and reproduction steps.
- Open a [Feature Request](https://github.com/sahsisunny/devdock/issues/new?template=feature_request.yml) to discuss bigger ideas before implementing.

## License

By contributing, you agree that your contributions will be licensed under the [MIT License](LICENSE).
