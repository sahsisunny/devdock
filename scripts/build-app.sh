#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
VERSION="${2:-1.1.0}"
BUILD_NUMBER="${3:-1}"
OUT_DIR="${ROOT_DIR}/dist"
APP_DIR="${OUT_DIR}/DevDock.app"
WIDGET_APPEX="${APP_DIR}/Contents/PlugIns/DevDockWidget.appex"

echo "Building DevDock (${CONFIG})..."
cd "${ROOT_DIR}"
swift build -c "${CONFIG}"

BIN_DIR="$(swift build -c "${CONFIG}" --show-bin-path)"
BIN_PATH="${BIN_DIR}/DevDock"

rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources" "${WIDGET_APPEX}/Contents/MacOS"

cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/DevDock"
cp "${ROOT_DIR}/Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"
cp "${ROOT_DIR}/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
cp "${ROOT_DIR}/Resources/app-copy.json" "${APP_DIR}/Contents/Resources/app-copy.json"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_DIR}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "${APP_DIR}/Contents/Info.plist"

# Build & embed macOS WidgetKit Desktop Widget extension (.appex)
echo "Building DevDockWidget.appex (${CONFIG})..."
SDK_PATH="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
SWIFTC_OPT="-Onone"
if [ "${CONFIG}" = "release" ]; then
    SWIFTC_OPT="-O"
fi

swiftc ${SWIFTC_OPT} \
    -parse-as-library \
    -application-extension \
    -target "${ARCH}-apple-macos14.0" \
    -sdk "${SDK_PATH}" \
    -framework WidgetKit \
    -framework SwiftUI \
    "${ROOT_DIR}/Sources/DevDockWidget/DevDockWidget.swift" \
    -o "${WIDGET_APPEX}/Contents/MacOS/DevDockWidget"

cp "${ROOT_DIR}/Sources/DevDockWidget/Info.plist" "${WIDGET_APPEX}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${WIDGET_APPEX}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "${WIDGET_APPEX}/Contents/Info.plist"

SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
echo "Signing DevDockWidget.appex with identity '${SIGN_IDENTITY}'..."
codesign --force --entitlements "${ROOT_DIR}/Sources/DevDockWidget/DevDockWidget.entitlements" --sign "${SIGN_IDENTITY}" "${WIDGET_APPEX}"

echo "Signing DevDock.app with identity '${SIGN_IDENTITY}'..."
codesign --force --sign "${SIGN_IDENTITY}" "${APP_DIR}"

# Register app & WidgetKit extension so macOS Desktop "Edit Widgets..." discovers it immediately
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "${LSREGISTER}" ]; then
    "${LSREGISTER}" -f "${APP_DIR}" || true
fi
if command -v pluginkit >/dev/null 2>&1; then
    pluginkit -a "${WIDGET_APPEX}" || true
fi

echo "Built ${APP_DIR}"
