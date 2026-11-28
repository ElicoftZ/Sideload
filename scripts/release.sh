#!/usr/bin/env bash
#
# Build a Lyra IPA and publish it as a GitHub Release for the Sideload
# Feather source. Run on a macOS host with Xcode installed.
#
# Usage:
#   ./scripts/release.sh [version] [--unsigned]
#
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./scripts/release.sh [version] [--unsigned]

  version     Marketing version. Defaults to CFBundleShortVersionString in
              Lyra's Info.plist.
  --unsigned  Build with code signing disabled, so Feather can sign the IPA
              on the device with the certificate stored in the app.

Without --unsigned the build is signed on this Mac; see README.md for the
required environment variables.
EOF
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
MANIFEST="$REPO_ROOT/app-repo.json"

LYRA_SOURCE_DIR="${LYRA_SOURCE_DIR:-$REPO_ROOT/../Lyra}"
PROJECT="$LYRA_SOURCE_DIR/Lyra.xcodeproj"
INFO_PLIST="$LYRA_SOURCE_DIR/Lyra/Info.plist"
SCHEME="Lyra"
BUNDLE_ID="com.organizationName.Lyra"

UNSIGNED=0
VERSION_ARG=""
for arg in "$@"; do
  case "$arg" in
    --unsigned) UNSIGNED=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Unknown option: $arg" >&2; usage >&2; exit 1 ;;
    *) VERSION_ARG="$arg" ;;
  esac
done

for tool in xcodebuild /usr/libexec/PlistBuddy jq gh git; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Missing required tool: $tool" >&2; exit 1; }
done

if [[ "$UNSIGNED" -eq 0 ]]; then
  for tool in security ditto; do
    command -v "$tool" >/dev/null 2>&1 || { echo "Missing required tool: $tool" >&2; exit 1; }
  done
  : "${SIGNING_CERTIFICATE_BASE64:?Set SIGNING_CERTIFICATE_BASE64 to a base64-encoded .p12, or pass --unsigned to sign on the device instead}"
  : "${SIGNING_CERTIFICATE_PASSWORD:?Set SIGNING_CERTIFICATE_PASSWORD for the .p12}"
  : "${PROVISIONING_PROFILE_BASE64:?Set PROVISIONING_PROFILE_BASE64 to a base64-encoded .mobileprovision}"
  : "${TEAM_ID:?Set TEAM_ID to the Apple Developer team ID}"
fi

[[ -f "$PROJECT/project.pbxproj" && -f "$INFO_PLIST" ]] || {
  echo "Lyra project not found at $LYRA_SOURCE_DIR; set LYRA_SOURCE_DIR to the Lyra checkout." >&2
  exit 1
}

VERSION="${VERSION_ARG:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST")}"
BUILD_NUMBER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$INFO_PLIST")"
TAG="v$VERSION"

REPO_SLUG="${GITHUB_REPOSITORY:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"
if gh release view "$TAG" --repo "$REPO_SLUG" >/dev/null 2>&1; then
  echo "Release $TAG already exists; bump the app version first." >&2
  exit 1
fi

WORK_DIR="$(mktemp -d)"
KEYCHAIN_PATH="$WORK_DIR/sideload.keychain-db"
KEYCHAIN_PASSWORD="${KEYCHAIN_PASSWORD:-sideload-$(date +%s)}"

cleanup() {
  security delete-keychain "$KEYCHAIN_PATH" >/dev/null 2>&1 || true
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

ARCHIVE_PATH="$WORK_DIR/Lyra.xcarchive"

if [[ "$UNSIGNED" -eq 1 ]]; then
  # No certificate touches this build: Feather signs it on the device with the
  # certificate you imported there, so it never has to leave your phone.
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath "$ARCHIVE_PATH" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    archive

  APP_PATH="$ARCHIVE_PATH/Products/Applications/$SCHEME.app"
  [[ -d "$APP_PATH" ]] || { echo "No $SCHEME.app was archived at $APP_PATH." >&2; exit 1; }

  mkdir -p "$WORK_DIR/Payload"
  cp -R "$APP_PATH" "$WORK_DIR/Payload/"
  ( cd "$WORK_DIR" && ditto -c -k --sequesterRsrc --keepParent Payload "$SCHEME.ipa" )
  IPA_PATH="$WORK_DIR/$SCHEME.ipa"

  ENTRY_DESCRIPTION="Unsigned build; Feather signs it on your device"
  RELEASE_NOTES="Lyra $VERSION (build $BUILD_NUMBER). Unsigned — Feather signs it with the certificate stored on your phone."
else
  printf '%s' "$SIGNING_CERTIFICATE_BASE64" | base64 --decode > "$WORK_DIR/signing.p12"
  printf '%s' "$PROVISIONING_PROFILE_BASE64" | base64 --decode > "$WORK_DIR/profile.mobileprovision"
  security cms -D -i "$WORK_DIR/profile.mobileprovision" > "$WORK_DIR/profile.plist"
  PROFILE_NAME="$(/usr/libexec/PlistBuddy -c 'Print :Name' "$WORK_DIR/profile.plist")"
  PROFILE_UUID="$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$WORK_DIR/profile.plist")"

  mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles"
  cp "$WORK_DIR/profile.mobileprovision" "$HOME/Library/MobileDevice/Provisioning Profiles/$PROFILE_UUID.mobileprovision"

  security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
  security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
  security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
  security import "$WORK_DIR/signing.p12" -k "$KEYCHAIN_PATH" -P "$SIGNING_CERTIFICATE_PASSWORD" \
    -T /usr/bin/codesign -T /usr/bin/security
  security set-key-partition-list -S 'apple-tool:,apple:,codesign:' -s \
    -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
  security list-keychains -d user -s "$KEYCHAIN_PATH" $(security list-keychains -d user | tr -d '"')

  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath "$ARCHIVE_PATH" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    PROVISIONING_PROFILE_SPECIFIER="$PROFILE_NAME" \
    archive

  cat > "$WORK_DIR/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>compileBitcode</key><false/>
  <key>method</key><string>development</string>
  <key>signingStyle</key><string>manual</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>provisioningProfiles</key>
  <dict>
    <key>$BUNDLE_ID</key><string>$PROFILE_NAME</string>
  </dict>
</dict>
</plist>
EOF

  EXPORT_DIR="$WORK_DIR/export"
  xcodebuild -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportPath "$EXPORT_DIR" \
    -exportOptionsPlist "$WORK_DIR/ExportOptions.plist"

  IPA_PATH="$EXPORT_DIR/$SCHEME.ipa"
  [[ -f "$IPA_PATH" ]] || IPA_PATH="$(find "$EXPORT_DIR" -maxdepth 1 -name '*.ipa' -print -quit)"

  ENTRY_DESCRIPTION="Signed release for Feather"
  RELEASE_NOTES="Signed Lyra $VERSION (build $BUILD_NUMBER) for Feather."
fi

[[ -n "$IPA_PATH" && -f "$IPA_PATH" ]] || { echo "No IPA was produced." >&2; exit 1; }
IPA_SIZE="$(stat -f%z "$IPA_PATH")"

DOWNLOAD_URL="https://github.com/$REPO_SLUG/releases/download/$TAG/$SCHEME.ipa"
gh release create "$TAG" "$IPA_PATH" \
  --repo "$REPO_SLUG" \
  --title "Lyra $VERSION" \
  --notes "$RELEASE_NOTES"

RELEASE_DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
jq --arg version "$VERSION" --arg build "$BUILD_NUMBER" --arg date "$RELEASE_DATE" \
   --arg url "$DOWNLOAD_URL" --argjson size "$IPA_SIZE" --arg description "$ENTRY_DESCRIPTION" '
  if any(.apps[0].versions[]?; .version == $version) then
    error("Version \($version) is already in app-repo.json; bump the app version first.")
  else . end
  | .apps[0].version = $version
  | .apps[0].versionDate = $date
  | .apps[0].size = $size
  | .apps[0].downloadURL = $url
  | .apps[0].versions = ([
      {
        version: $version,
        buildVersion: $build,
        date: $date,
        localizedDescription: $description,
        size: $size,
        downloadURL: $url,
        minOSVersion: "26.0"
      }
    ] + (.apps[0].versions // []))
' "$MANIFEST" > "$MANIFEST.tmp"
mv "$MANIFEST.tmp" "$MANIFEST"

git -C "$REPO_ROOT" add app-repo.json
if ! git -C "$REPO_ROOT" diff --cached --quiet; then
  git -C "$REPO_ROOT" commit -m "Update Feather source for Lyra $VERSION"
  git -C "$REPO_ROOT" push origin HEAD
fi

echo "Published: $DOWNLOAD_URL"
echo "Feather source: https://raw.githubusercontent.com/$REPO_SLUG/main/app-repo.json"
