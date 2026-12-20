#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEFAULT_VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION" 2>/dev/null || echo "1.1.4")"
VER="${1:-${DEFAULT_VERSION}}"
TAG="v${VER}"
OUT_FILE="${ROOT_DIR}/dist/RELEASE_NOTES.md"
SUMS_FILE="${ROOT_DIR}/dist/SHA256SUMS.txt"

cd "${ROOT_DIR}"

PREV_TAG="$(git tag --sort=-v:refname | grep -v "^${TAG}$" | head -n 1 || true)"
if [[ -n "$PREV_TAG" ]]; then
    CHANGES="$(git log "${PREV_TAG}..HEAD" --no-merges --pretty=format:"- %s (%h)" | grep -vE '^- release\(' | head -n 40 || true)"
else
    CHANGES="$(git log -n 25 --no-merges --pretty=format:"- %s (%h)" | grep -vE '^- release\(' || true)"
fi
if [[ -z "$CHANGES" ]]; then
    CHANGES="- Release DevDock ${TAG}"
fi

DMG_NAME="DevDock-${VER}.dmg"
ZIP_NAME="DevDock-${VER}-macOS.zip"
DMG_SHA="$(awk -v name="${DMG_NAME}" '$2==name || $2=="*"name {print $1; exit}' "${SUMS_FILE}" 2>/dev/null || true)"
ZIP_SHA="$(awk -v name="${ZIP_NAME}" '$2==name || $2=="*"name {print $1; exit}' "${SUMS_FILE}" 2>/dev/null || true)"
DMG_SHA="${DMG_SHA:-N/A}"
ZIP_SHA="${ZIP_SHA:-N/A}"
REPO="${GITHUB_REPOSITORY:-sahsisunny/devdock}"

cat > "${OUT_FILE}" <<EOF
## DevDock ${TAG}

Developer Workspace & Project Command Center for macOS, Windows, and Linux.

### What's Changed
${CHANGES}

### Downloads
- **macOS (Swift 6 + Menu Bar Status Widget)**: \`DevDock-${VER}.dmg\` · \`DevDock-${VER}-macOS.zip\`
- **Windows (x64 & ARM64)**: \`DevDock-${VER}-win-x64-setup.exe\` · \`DevDock-${VER}-win-arm64-setup.exe\` · \`DevDock-${VER}-win-x64-portable.exe\` · \`DevDock-${VER}-win-arm64-portable.exe\` · \`DevDock-${VER}-win-x64.msi\` · \`DevDock-${VER}-win-x64.zip\` · \`DevDock-${VER}-win-arm64.zip\`
- **Linux (x64 & ARM64)**: \`DevDock-${VER}-linux-x86_64.AppImage\` · \`DevDock-${VER}-linux-arm64.AppImage\` · \`DevDock-${VER}-linux-amd64.deb\` · \`DevDock-${VER}-linux-arm64.deb\` · \`DevDock-${VER}-linux-x86_64.rpm\` · \`DevDock-${VER}-linux-aarch64.rpm\` · \`DevDock-${VER}-linux-x64.pacman\` · \`DevDock-${VER}-linux-x64.tar.gz\` · \`DevDock-${VER}-linux-arm64.tar.gz\`
- **Checksums**: \`SHA256SUMS.txt\`

### Installing DevDock on macOS
1. Open **\`DevDock-${VER}.dmg\`** and drag **DevDock.app** into **Applications** (open it from **Applications**, not from inside the DMG).
2. Open **DevDock**. macOS says it can't verify the app — click **Done** (not **Move to Bin**).
3. Go to **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**.
4. Confirm with Touch ID or your password, then click **Open**. This is a one-time step.

> **Advanced / alternative:** After moving **DevDock.app** to **Applications**, you can clear the quarantine attribute in Terminal: \`xattr -dr com.apple.quarantine /Applications/DevDock.app\`

### Why this warning?
DevDock is open source and not notarized because notarization requires a paid Apple Developer membership (\$99/yr). macOS Gatekeeper stays fully enabled.

### Verify your download
- \`DevDock-${VER}.dmg\`: \`${DMG_SHA}\`
- \`DevDock-${VER}-macOS.zip\`: \`${ZIP_SHA}\`

\`\`\`bash
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
gh attestation verify DevDock-${VER}.dmg --repo ${REPO}
\`\`\`
EOF

echo "Generated ${OUT_FILE}"
