# homebrew-devdock

Official Homebrew tap for [DevDock](https://github.com/sahsisunny/devdock).

Building from source via Homebrew avoids macOS Gatekeeper quarantine warnings because the app is compiled and ad-hoc signed locally on your Mac.

## Requirements

- macOS 14+
- Xcode 16.0+ (required for Swift 6.0)

## Install

```bash
brew tap sahsisunny/devdock
brew install devdock
```

Link `DevDock.app` into `/Applications`:

```bash
ln -sf "$(brew --prefix devdock)/DevDock.app" /Applications/DevDock.app
```

(Or using Homebrew's `opt_prefix` path: `ln -sf "#{opt_prefix}/DevDock.app" /Applications/DevDock.app` as printed in `brew info devdock`.)
