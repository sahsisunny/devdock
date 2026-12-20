#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEFAULT_VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION" 2>/dev/null || echo "1.1.4")"
CONFIG="${1:-release}"
VERSION="${2:-${DEFAULT_VERSION}}"
BUILD_NUMBER="${3:-1}"
OUT_DIR="${ROOT_DIR}/dist"
APP_DIR="${OUT_DIR}/DevDock.app"

echo "Building DevDock (${CONFIG})..."
cd "${ROOT_DIR}"
swift build -c "${CONFIG}"

BIN_DIR="$(swift build -c "${CONFIG}" --show-bin-path)"
BIN_PATH="${BIN_DIR}/DevDock"

rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"

cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/DevDock"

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

cp "${ROOT_DIR}/Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"
cp "${ROOT_DIR}/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
cp "${ROOT_DIR}/Resources/app-copy.json" "${APP_DIR}/Contents/Resources/app-copy.json"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_DIR}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "${APP_DIR}/Contents/Info.plist"

SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
echo "Signing DevDock.app with identity '${SIGN_IDENTITY}'..."
codesign --force --sign "${SIGN_IDENTITY}" "${APP_DIR}"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "${LSREGISTER}" ]; then
    "${LSREGISTER}" -f "${APP_DIR}" || true
fi

echo "Built ${APP_DIR}"
