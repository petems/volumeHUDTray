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

# Prints which notarization credentials are available: "profile", "apikey" or "none".
notary_credentials() {
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    echo profile
  elif [[ -n "${AC_API_KEY_PATH:-}" ]]; then
    echo apikey
  else
    echo none
  fi
}

# Submits a file and waits. Exits the script unless Apple returns "Accepted", because
# `notarytool submit --wait` can exit 0 for a rejected ("Invalid") submission.
notarize() {
  local file="$1" result status
  local args=(--wait --output-format json)
  case "$(notary_credentials)" in
    profile) args+=(--keychain-profile "$NOTARY_PROFILE") ;;
    apikey) args+=(--key "$AC_API_KEY_PATH" --key-id "${AC_API_KEY_ID:?}" --issuer "${AC_API_ISSUER_ID:?}") ;;
  esac
  result="$(xcrun notarytool submit "$file" "${args[@]}")"
  echo "$result"
  status="$(plutil -extract status raw - <<<"$result" 2>/dev/null || true)"
  if [[ "$status" != "Accepted" ]]; then
    echo "error: notarization of $(basename "$file") finished with status '${status:-unknown}'" >&2
    exit 1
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
if [[ "$(notary_credentials)" != "none" ]]; then
  echo "==> Notarizing app"
  ditto -c -k --keepParent "$APP" "$DIST/app.zip"
  notarize "$DIST/app.zip"
  rm -f "$DIST/app.zip"
  xcrun stapler staple "$APP"
  NOTARIZED=1
elif [[ "${REQUIRE_NOTARIZATION:-0}" == "1" ]]; then
  echo "error: REQUIRE_NOTARIZATION=1 but no notarization credentials are set" >&2
  exit 1
else
  echo "warning: no notarization credentials; the app and DMG will be signed but not notarized" >&2
fi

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
