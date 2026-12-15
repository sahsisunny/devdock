#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VER="${1:-1.0.0}"
TAG="v${VER}"
OUT_FILE="${ROOT_DIR}/dist/RELEASE_NOTES.md"
SUMS_FILE="${ROOT_DIR}/dist/SHA256SUMS.txt"

cd "${ROOT_DIR}"

PREV_TAG="$(git tag --sort=-v:refname | grep -v "^${TAG}$" | head -n 1 || true)"
if [[ -n "$PREV_TAG" ]]; then
    CHANGES="$(git log "${PREV_TAG}..HEAD" --no-merges --pretty=format:"- %s (%h)" | head -n 40 || true)"
else
    CHANGES="$(git log -n 25 --no-merges --pretty=format:"- %s (%h)" || true)"
fi
if [[ -z "$CHANGES" ]]; then
    CHANGES="- Initial release of DevDock ${TAG}"
fi

DMG_SHA="$(awk 'NR==1 {print $1}' "${SUMS_FILE}" 2>/dev/null || echo "N/A")"
ZIP_SHA="$(awk 'NR==2 {print $1}' "${SUMS_FILE}" 2>/dev/null || echo "N/A")"

cat > "${OUT_FILE}" <<EOF
## DevDock ${TAG}

Developer Workspace & Project Command Center for macOS.

### What's Changed
${CHANGES}

### Downloads
- **\`DevDock-${VER}.dmg\`** — macOS Drag-and-Drop Installer
- **\`DevDock-${VER}-macOS.zip\`** — Portable App Archive

### How to Install
1. Download **\`DevDock-${VER}.dmg\`** and open it.
2. Drag **DevDock.app** into your **Applications** folder.
3. Launch **DevDock** from Applications.
   > If macOS shows an *"unidentified developer"* prompt on first launch, right-click **DevDock.app** → **Open**, or run:
   > \`\`\`bash
   > xattr -cr /Applications/DevDock.app
   > \`\`\`

### SHA-256 Checksums
- \`DevDock-${VER}.dmg\`: \`${DMG_SHA}\`
- \`DevDock-${VER}-macOS.zip\`: \`${ZIP_SHA}\`
EOF

echo "Generated ${OUT_FILE}"
