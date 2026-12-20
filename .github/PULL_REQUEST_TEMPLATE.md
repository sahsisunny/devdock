## Summary
-

## Affected Areas
- [ ] macOS (`Sources/`, `Tests/`)
- [ ] Electron (`electron/`)
- [ ] Web (`web/`)
- [ ] Docs / CI / Scripts

## Verification
- [ ] `swift test` (if macOS changed)
- [ ] `cd electron && npm run build` (if Electron changed)
- [ ] `cd web && npx tsc --noEmit --incremental false && npm run build` (if Web changed)
