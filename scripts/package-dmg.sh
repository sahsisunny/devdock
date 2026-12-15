#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
APP_DIR="${ROOT_DIR}/dist/DevDock.app"
STAGING_DIR="${ROOT_DIR}/dist/dmg-staging"
RW_DMG="${ROOT_DIR}/dist/DevDock-temp.dmg"
FINAL_DMG="${ROOT_DIR}/dist/DevDock-${VERSION}.dmg"
VOLUME_NAME="DevDock"

if [[ ! -d "${APP_DIR}" ]]; then
    echo "Error: ${APP_DIR} not found. Run scripts/build-app.sh first." >&2
    exit 1
fi

if [[ -d "/Volumes/${VOLUME_NAME}" ]]; then
    hdiutil detach "/Volumes/${VOLUME_NAME}" -force >/dev/null 2>&1 || true
fi

rm -rf "${STAGING_DIR}" "${RW_DMG}" "${FINAL_DMG}"
mkdir -p "${STAGING_DIR}/.background"

cp -R "${APP_DIR}" "${STAGING_DIR}/DevDock.app"
ln -sfn /Applications "${STAGING_DIR}/Applications"
cp "${ROOT_DIR}/Resources/AppIcon.icns" "${STAGING_DIR}/.VolumeIcon.icns"

echo "Rendering Retina DMG background..."
swift "${ROOT_DIR}/scripts/render_dmg_bg.swift" "${STAGING_DIR}/.background/background.png"

# Create writable DMG
hdiutil create -volname "${VOLUME_NAME}" \
    -srcfolder "${STAGING_DIR}" \
    -ov -format UDRW \
    -fs HFS+ \
    "${RW_DMG}" >/dev/null

# Mount writable DMG and style Finder window
MOUNT_OUT=$(hdiutil attach -readwrite -noverify -noautoopen "${RW_DMG}")
MOUNT_POINT=$(echo "${MOUNT_OUT}" | grep -o '/Volumes/.*' | head -n 1 || true)

if [[ -n "${MOUNT_POINT}" ]]; then
    SetFile -a C "${MOUNT_POINT}" 2>/dev/null || true

    if [[ -z "${CI:-}" ]]; then
        osascript <<EOF
tell application "Finder"
    tell disk "${VOLUME_NAME}"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set pathbar visible of container window to false
        set sidebar width of container window to 0
        set bounds of container window to {240, 180, 900, 600}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 128
        set text size of viewOptions to 13
        set background picture of viewOptions to file ".background:background.png"
        set position of item "DevDock.app" of container window to {185, 225}
        set position of item "Applications" of container window to {475, 225}
        close
        open
        update without registering applications
        delay 2
    end tell
end tell
EOF
    fi

    sync
    hdiutil detach "${MOUNT_POINT}" >/dev/null || hdiutil detach "${MOUNT_POINT}" -force >/dev/null
fi

# Convert to compressed read-only DMG
hdiutil convert "${RW_DMG}" -format UDZO -imagekey zlib-level=9 -o "${FINAL_DMG}" >/dev/null
rm -f "${RW_DMG}"
rm -rf "${STAGING_DIR}"

echo "Created ${FINAL_DMG}"
