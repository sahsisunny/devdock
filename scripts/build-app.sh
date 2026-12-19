#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
VERSION="${2:-1.1.3}"
BUILD_NUMBER="${3:-1}"
OUT_DIR="${ROOT_DIR}/dist"
APP_DIR="${OUT_DIR}/DevDock.app"

echo "Building DevDock (${CONFIG})..."
cd "${ROOT_DIR}"
swift build -c "${CONFIG}"

BIN_DIR="$(swift build -c "${CONFIG}" --show-bin-path)"
BIN_PATH="${BIN_DIR}/DevDock"
MCP_BIN_PATH="${BIN_DIR}/devdock-mcp"

if [[ ! -x "${MCP_BIN_PATH}" ]]; then
    echo "Error: MCP helper binary not found at ${MCP_BIN_PATH}" >&2
    exit 1
fi

rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Helpers" "${APP_DIR}/Contents/Resources"

cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/DevDock"
cp "${MCP_BIN_PATH}" "${APP_DIR}/Contents/Helpers/devdock-mcp"
chmod +x "${APP_DIR}/Contents/Helpers/devdock-mcp"

# SwiftPM's Swift Build system embeds minos as the Mach-O sdk version (14.0),
# which disables macOS 26+ native Liquid Glass compatibility mode.
# Preserve minos 14.0 for backwards compatibility while stamping the actual SDK version.
SDK_VERSION="$(xcrun --show-sdk-version)"
MIN_OS_VERSION="$(vtool -show-build "${APP_DIR}/Contents/MacOS/DevDock" | awk '/minos /{print $2; exit}')"
MIN_OS_VERSION="${MIN_OS_VERSION:-14.0}"
if [ -n "${SDK_VERSION}" ] && command -v vtool >/dev/null 2>&1; then
    echo "Stamping Mach-O build version (minos ${MIN_OS_VERSION}, sdk ${SDK_VERSION}) for native Liquid Glass..."
    vtool -set-build-version macos "${MIN_OS_VERSION}" "${SDK_VERSION}" \
        -replace \
        -output "${APP_DIR}/Contents/MacOS/DevDock.tmp" \
        "${APP_DIR}/Contents/MacOS/DevDock"
    mv "${APP_DIR}/Contents/MacOS/DevDock.tmp" "${APP_DIR}/Contents/MacOS/DevDock"
    chmod +x "${APP_DIR}/Contents/MacOS/DevDock"
fi

# Verify helper matches main binary architectures
APP_ARCHS="$(lipo -archs "${APP_DIR}/Contents/MacOS/DevDock")"
MCP_ARCHS="$(lipo -archs "${APP_DIR}/Contents/Helpers/devdock-mcp")"
if [[ "${APP_ARCHS}" != "${MCP_ARCHS}" ]]; then
    echo "Error: Architecture mismatch between DevDock (${APP_ARCHS}) and devdock-mcp (${MCP_ARCHS})" >&2
    exit 1
fi

cp "${ROOT_DIR}/Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"
cp "${ROOT_DIR}/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
cp "${ROOT_DIR}/Resources/app-copy.json" "${APP_DIR}/Contents/Resources/app-copy.json"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_DIR}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "${APP_DIR}/Contents/Info.plist"

# Inside-out code signing: sign embedded helper(s) before signing the outer app bundle.
# To enable Developer ID + hardened runtime later, add `--options runtime --timestamp` to SIGN_ARGS.
SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
SIGN_ARGS=(--force --sign "${SIGN_IDENTITY}")
if [[ "${SIGN_IDENTITY}" != "-" && "${CODESIGN_HARDENED_RUNTIME:-0}" == "1" ]]; then
    SIGN_ARGS+=(--options runtime --timestamp)
fi

echo "Signing devdock-mcp helper with identity '${SIGN_IDENTITY}'..."
codesign "${SIGN_ARGS[@]}" "${APP_DIR}/Contents/Helpers/devdock-mcp"

echo "Signing DevDock.app with identity '${SIGN_IDENTITY}'..."
codesign "${SIGN_ARGS[@]}" "${APP_DIR}"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "${LSREGISTER}" ]; then
    "${LSREGISTER}" -f "${APP_DIR}" || true
fi

echo "Built ${APP_DIR}"
