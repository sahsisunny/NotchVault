#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PATH="${ROOT_DIR}/dist/NotchVault.app"
OUTPUT_DMG=""
VOLNAME="NotchVault"
VERSION=""
ICON_PATH="${ROOT_DIR}/Resources/AppIcon.icns"

# Window geometry (matches render-dmg-background.swift logical dimensions)
WIN_WIDTH=640
WIN_HEIGHT=400
TITLEBAR_HEIGHT=32
ICON_SIZE=112
TEXT_SIZE=13
LEFT_X=174
RIGHT_X=466
CARD_CENTER_Y=214
ICON_Y=201

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

Options:
  --app <path>       Path to .app bundle (default: dist/NotchVault.app)
  --output <path>    Output .dmg path (default: dist/release/NotchVault-<version>-macOS.dmg)
  --volname <name>   DMG volume name (default: NotchVault)
  --version <ver>    Display version in installer header (default: Info.plist CFBundleShortVersionString)
  --icon <path>      Optional .icns file used as DMG volume icon (default: Resources/AppIcon.icns)
  -h, --help         Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --app) APP_PATH="$2"; shift 2 ;;
        --output) OUTPUT_DMG="$2"; shift 2 ;;
        --volname) VOLNAME="$2"; shift 2 ;;
        --version) VERSION="$2"; shift 2 ;;
        --icon) ICON_PATH="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option '$1'" >&2; usage; exit 1 ;;
    esac
done

if [[ ! -d "${APP_PATH}" ]]; then
    echo "error: app bundle not found at ${APP_PATH}" >&2
    exit 1
fi

APP_NAME="$(basename "${APP_PATH}")"
DISPLAY_NAME="${APP_NAME%.app}"
INFO_PLIST="${APP_PATH}/Contents/Info.plist"

if [[ -z "${VERSION}" && -f "${INFO_PLIST}" ]]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${INFO_PLIST}" 2>/dev/null || echo "")"
fi

if [[ -z "${OUTPUT_DMG}" ]]; then
    if [[ -n "${VERSION}" ]]; then
        OUTPUT_DMG="${ROOT_DIR}/dist/release/${DISPLAY_NAME}-${VERSION}-macOS.dmg"
    else
        OUTPUT_DMG="${ROOT_DIR}/dist/release/${DISPLAY_NAME}-macOS.dmg"
    fi
fi

mkdir -p "$(dirname "${OUTPUT_DMG}")"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchvault-dmg.XXXXXX")"
STAGE_DIR="${TMP_DIR}/stage"
BG_DIR="${TMP_DIR}/bg"
RW_DMG="${TMP_DIR}/${DISPLAY_NAME}-rw.dmg"
ATTACHED_DEVICE=""
MOUNT_DIR=""

cleanup() {
    if [[ -n "${ATTACHED_DEVICE}" ]]; then
        hdiutil detach "${ATTACHED_DEVICE}" -quiet >/dev/null 2>&1 \
            || hdiutil detach "${ATTACHED_DEVICE}" -force -quiet >/dev/null 2>&1 \
            || true
    fi
    rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

echo "==> Rendering Retina DMG background (${WIN_WIDTH}x${WIN_HEIGHT} @ 1x & 2x)..."
mkdir -p "${BG_DIR}" "${STAGE_DIR}/.background"
swift "${ROOT_DIR}/scripts/render-dmg-background.swift" \
    --out-dir "${BG_DIR}" \
    --app-name "${DISPLAY_NAME}" \
    --version "${VERSION}" \
    --width "${WIN_WIDTH}" \
    --height "${WIN_HEIGHT}" \
    --left-x "${LEFT_X}" \
    --right-x "${RIGHT_X}" \
    --card-y "${CARD_CENTER_Y}" \
    --icon-y "${ICON_Y}"

tiffutil -cathidpicheck \
    "${BG_DIR}/background.png" \
    "${BG_DIR}/background@2x.png" \
    -out "${STAGE_DIR}/.background/background.tiff" >/dev/null

echo "==> Staging DMG contents..."
# Preserve bundle metadata, symlinks, and code signature
ditto "${APP_PATH}" "${STAGE_DIR}/${APP_NAME}"
ln -s /Applications "${STAGE_DIR}/Applications"

APP_SIZE_MB="$(du -sm "${STAGE_DIR}" | awk '{print $1}')"
DMG_SIZE_MB=$(( APP_SIZE_MB + 64 ))
if (( DMG_SIZE_MB < 120 )); then
    DMG_SIZE_MB=120
fi

if [[ -d "/Volumes/${VOLNAME}" ]]; then
    echo "error: /Volumes/${VOLNAME} is already mounted. Eject it first (hdiutil detach '/Volumes/${VOLNAME}') and retry." >&2
    exit 1
fi

echo "==> Creating read-write DMG (${DMG_SIZE_MB} MB)..."
hdiutil create \
    -srcfolder "${STAGE_DIR}" \
    -volname "${VOLNAME}" \
    -fs HFS+ \
    -fsargs "-c c=64,a=16,e=16" \
    -format UDRW \
    -size "${DMG_SIZE_MB}m" \
    "${RW_DMG}" >/dev/null

echo "==> Attaching DMG to apply custom Finder layout..."
ATTACH_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "${RW_DMG}")"
ATTACHED_DEVICE="$(echo "${ATTACH_OUT}" | awk '/\/dev\// {print $1; exit}')"
MOUNT_DIR="$(echo "${ATTACH_OUT}" | grep -Eo '/Volumes/.*$' | tail -n 1)"

if [[ -z "${ATTACHED_DEVICE}" || -z "${MOUNT_DIR}" ]]; then
    echo "error: failed to determine mounted DMG device/path" >&2
    echo "${ATTACH_OUT}" >&2
    exit 1
fi

# Hide background folder before Finder reads it
if command -v SetFile >/dev/null 2>&1; then
    SetFile -a V "${MOUNT_DIR}/.background" || true
fi

DISK_NAME="$(basename "${MOUNT_DIR}")"
WIN_LEFT=260
WIN_TOP=180
WIN_RIGHT=$(( WIN_LEFT + WIN_WIDTH ))
WIN_BOTTOM=$(( WIN_TOP + WIN_HEIGHT + TITLEBAR_HEIGHT ))

# Ensure Finder is running (helpful on fresh headless CI runners)
open -g -a Finder >/dev/null 2>&1 || true
sleep 1

echo "==> Configuring Finder window (${WIN_WIDTH}x$(( WIN_HEIGHT + TITLEBAR_HEIGHT )))..."
osascript <<EOF
with timeout of 120 seconds
    tell application "Finder"
        set targetDisk to disk "${DISK_NAME}"
        repeat 15 times
            if exists targetDisk then exit repeat
            delay 0.4
        end repeat

        tell targetDisk
            open
            set win to container window
            set current view of win to icon view
            set toolbar visible of win to false
            set statusbar visible of win to false
            set bounds of win to {${WIN_LEFT}, ${WIN_TOP}, ${WIN_RIGHT}, ${WIN_BOTTOM}}

            set viewOptions to the icon view options of win
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to ${ICON_SIZE}
            set text size of viewOptions to ${TEXT_SIZE}
            set label position of viewOptions to bottom
            set shows icon preview of viewOptions to true
            set shows item info of viewOptions to false
            set background picture of viewOptions to file ".background:background.tiff"

            set position of item "${APP_NAME}" of win to {${LEFT_X}, ${ICON_Y}}
            set position of item "Applications" of win to {${RIGHT_X}, ${ICON_Y}}

            close
            open
            set win to container window
            update without registering applications
            delay 1.5
            -- Re-assert bounds & positions after Finder refreshes chrome state
            set bounds of win to {${WIN_LEFT}, ${WIN_TOP}, ${WIN_RIGHT}, ${WIN_BOTTOM}}
            set position of item "${APP_NAME}" of win to {${LEFT_X}, ${ICON_Y}}
            set position of item "Applications" of win to {${RIGHT_X}, ${ICON_Y}}
            delay 0.5
            close
        end tell
    end tell
end timeout
EOF

# Apply custom volume icon AFTER Finder closes the window — macOS Finder can otherwise
# remove .VolumeIcon.icns during `background picture` / `update without registering applications`.
if [[ -f "${ICON_PATH}" ]]; then
    cp "${ICON_PATH}" "${MOUNT_DIR}/.VolumeIcon.icns"
    if command -v SetFile >/dev/null 2>&1; then
        SetFile -a V "${MOUNT_DIR}/.VolumeIcon.icns" || true
        SetFile -a C "${MOUNT_DIR}" || true
    fi
fi

# Prevent stray permission issues and flush .DS_Store cleanly
chmod -Rf go-w "${MOUNT_DIR}" 2>/dev/null || true
sync
sleep 1

echo "==> Detaching ${ATTACHED_DEVICE}..."
for attempt in 1 2 3 4 5; do
    if hdiutil detach "${ATTACHED_DEVICE}" -quiet 2>/dev/null; then
        ATTACHED_DEVICE=""
        break
    fi
    sleep 1
done
if [[ -n "${ATTACHED_DEVICE}" ]]; then
    hdiutil detach "${ATTACHED_DEVICE}" -force -quiet
    ATTACHED_DEVICE=""
fi

echo "==> Compressing final DMG -> ${OUTPUT_DMG}..."
hdiutil convert "${RW_DMG}" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -ov \
    -o "${OUTPUT_DMG}" >/dev/null

echo "==> Verifying DMG integrity..."
hdiutil verify "${OUTPUT_DMG}"

ls -lh "${OUTPUT_DMG}"
echo "==> Done: ${OUTPUT_DMG}"
