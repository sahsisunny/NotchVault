#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="NotchVault"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

cd "${ROOT_DIR}"

echo "==> Running unit tests..."
swift test

echo "==> Building release binary..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)"
EXECUTABLE="${BIN_PATH}/${APP_NAME}"
RESOURCE_BUNDLE="${BIN_PATH}/${APP_NAME}_${APP_NAME}.bundle"

if [[ ! -x "${EXECUTABLE}" ]]; then
    echo "error: release executable not found at ${EXECUTABLE}" >&2
    exit 1
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
cp "${ROOT_DIR}/Packaging/Info.plist" "${CONTENTS_DIR}/Info.plist"

if [[ -f "${ROOT_DIR}/Resources/AppIcon.icns" ]]; then
    cp "${ROOT_DIR}/Resources/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

if [[ ! -d "${RESOURCE_BUNDLE}" ]]; then
    echo "error: resource bundle not found at ${RESOURCE_BUNDLE}" >&2
    exit 1
fi
cp -R "${RESOURCE_BUNDLE}" "${RESOURCES_DIR}/"

COPIED_BUNDLE="${RESOURCES_DIR}/${APP_NAME}_${APP_NAME}.bundle"
for required_asset in AppIcon.png DevDockIcon.png FolderMintIcon.png ReclaimIcon.png; do
    if [[ ! -f "${COPIED_BUNDLE}/${required_asset}" && ! -f "${COPIED_BUNDLE}/Contents/Resources/${required_asset}" ]]; then
        echo "error: missing required bundled asset ${required_asset}" >&2
        exit 1
    fi
done

echo "==> Checking binary does not link SwiftPM's crashing Bundle.module accessor..."
if strings "${MACOS_DIR}/${APP_NAME}" | grep -Eq "could not load resource bundle: from |unable to find bundle named ${APP_NAME}_${APP_NAME}"; then
    echo "error: packaged executable references SwiftPM's Bundle.module accessor; load resources via Bundle.main.resourceURL instead" >&2
    exit 1
fi

echo "==> Signing (${SIGN_IDENTITY})..."
if [[ "${SIGN_IDENTITY}" == "-" ]]; then
    codesign --force --deep --entitlements "${ROOT_DIR}/Packaging/NotchVault.entitlements" --sign - "${APP_BUNDLE}"
else
    codesign --force --deep --options runtime --timestamp --entitlements "${ROOT_DIR}/Packaging/NotchVault.entitlements" --sign "${SIGN_IDENTITY}" "${APP_BUNDLE}"
fi

echo "==> Verifying signature..."
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"

echo "==> Done: ${APP_BUNDLE}"
