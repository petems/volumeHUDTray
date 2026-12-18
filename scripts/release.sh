#!/usr/bin/env bash
# Build, sign, notarize and package volumeHUDTray as a DMG.
#
# Usage: scripts/release.sh <version>        e.g. scripts/release.sh 1.0.0
#
# Notarization credentials, checked in this order:
#   NOTARY_PROFILE                              a `xcrun notarytool store-credentials` keychain profile (local)
#   AC_API_KEY_PATH, AC_API_KEY_ID, AC_API_ISSUER_ID   an App Store Connect API key (CI)
# With neither set, the DMG is signed but not notarized, unless REQUIRE_NOTARIZATION=1, which fails.
#
# Optional: BUILD_NUMBER (defaults to 1), DIST_DIR (defaults to ./dist).
set -euo pipefail

VERSION="${1:?usage: scripts/release.sh <version>}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "error: version must be X.Y.Z (CFBundleShortVersionString allows only digits and dots)" >&2
  exit 1
fi
BUILD_NUMBER="${BUILD_NUMBER:-1}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${DIST_DIR:-$ROOT/dist}"
APP_NAME="VolumeHUDTray.app"
DMG="$DIST/volumeHUDTray-$VERSION.dmg"
SIGN_ID="Developer ID Application"

notarize() {
  local file="$1"
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$file" --keychain-profile "$NOTARY_PROFILE" --wait
  elif [[ -n "${AC_API_KEY_PATH:-}" ]]; then
    xcrun notarytool submit "$file" --key "$AC_API_KEY_PATH" \
      --key-id "${AC_API_KEY_ID:?}" --issuer "${AC_API_ISSUER_ID:?}" --wait
  elif [[ "${REQUIRE_NOTARIZATION:-0}" == "1" ]]; then
    echo "error: REQUIRE_NOTARIZATION=1 but no notarization credentials are set" >&2
    exit 1
  else
    echo "warning: no notarization credentials; skipping notarization of $(basename "$file")" >&2
    return 1
  fi
}

xcbeautify_or_cat() {
  if command -v xcbeautify >/dev/null; then xcbeautify; else cat; fi
}

rm -rf "$DIST"
mkdir -p "$DIST"

echo "==> Archiving $VERSION ($BUILD_NUMBER)"
xcodebuild -quiet -project "$ROOT/volumeHUD.xcodeproj" -scheme volumeHUD -configuration Release \
  -archivePath "$DIST/volumeHUDTray.xcarchive" \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  archive | xcbeautify_or_cat

echo "==> Exporting Developer ID app"
xcodebuild -quiet -exportArchive -archivePath "$DIST/volumeHUDTray.xcarchive" \
  -exportOptionsPlist "$ROOT/packaging/ExportOptions.plist" \
  -exportPath "$DIST/export" | xcbeautify_or_cat
APP="$DIST/export/$APP_NAME"
codesign --verify --deep --strict --verbose=2 "$APP"

NOTARIZED=0
echo "==> Notarizing app"
ditto -c -k --keepParent "$APP" "$DIST/app.zip"
if notarize "$DIST/app.zip"; then
  xcrun stapler staple "$APP"
  NOTARIZED=1
fi
rm -f "$DIST/app.zip"

echo "==> Building DMG"
STAGING="$DIST/dmg"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/$APP_NAME"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "volumeHUDTray $VERSION" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGING"
codesign --force --timestamp --sign "$SIGN_ID" "$DMG"

if [[ "$NOTARIZED" == "1" ]]; then
  echo "==> Notarizing DMG"
  notarize "$DMG"
  xcrun stapler staple "$DMG"
  spctl --assess --type exec --verbose=2 "$APP"
  spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
fi

shasum -a 256 "$DMG" | tee "$DMG.sha256"
echo "==> Done: $DMG (notarized: $NOTARIZED)"
