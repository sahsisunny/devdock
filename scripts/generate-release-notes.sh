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
REPO="${GITHUB_REPOSITORY:-sahsisunny/devdock}"

cat > "${OUT_FILE}" <<EOF
## DevDock ${TAG}

Developer Workspace & Project Command Center for macOS.

### What's Changed
${CHANGES}

### Downloads
- **\`DevDock-${VER}.dmg\`** — macOS Drag-and-Drop Installer
- **\`DevDock-${VER}-macOS.zip\`** — Portable App Archive

### Installing DevDock
1. Open **\`DevDock-${VER}.dmg\`** and drag **DevDock.app** into **Applications** (open it from **Applications**, not from inside the DMG).
2. Open **DevDock**. macOS says it can't verify the app — click **Done** (not **Move to Bin**).
3. Go to **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway**.
4. Confirm with Touch ID or your password, then click **Open**. This is a one-time step.

> **Advanced / alternative:** After moving **DevDock.app** to **Applications**, you can clear the quarantine attribute in Terminal: `xattr -dr com.apple.quarantine /Applications/DevDock.app`

### Why this warning?
DevDock is open source and not notarized because notarization requires a paid Apple Developer membership (\$99/yr). macOS Gatekeeper stays fully enabled.

### Verify your download
- \`DevDock-${VER}.dmg\`: \`${DMG_SHA}\`
- \`DevDock-${VER}-macOS.zip\`: \`${ZIP_SHA}\`

\`\`\`bash
shasum -a 256 -c SHA256SUMS.txt
gh attestation verify DevDock-${VER}.dmg --repo ${REPO}
\`\`\`
EOF

echo "Generated ${OUT_FILE}"
