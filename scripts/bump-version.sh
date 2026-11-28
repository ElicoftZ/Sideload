#!/usr/bin/env bash
#
# Bump Lyra's patch version by 0.0.1 and its build number by one.
#
# Every change ships as a new patch version (1.0.0 -> 1.0.1 -> 1.0.2), so this
# is the only step needed to move a release forward. Run it before
# scripts/release.sh; both read the values it writes.
#
# Usage:
#   ./scripts/bump-version.sh
#
# Set LYRA_SOURCE_DIR when Lyra is not beside this repository.
#
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
LYRA_SOURCE_DIR="${LYRA_SOURCE_DIR:-$REPO_ROOT/../Lyra}"
INFO_PLIST="$LYRA_SOURCE_DIR/Lyra/Info.plist"

[[ -f "$INFO_PLIST" ]] || {
  echo "Lyra Info.plist not found at $INFO_PLIST; set LYRA_SOURCE_DIR." >&2
  exit 1
}

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST")"
BUILD_NUMBER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$INFO_PLIST")"

# Split the marketing version and add one to the patch component. A version
# with no patch component (1.0) becomes 1.0.1.
IFS=. read -r major minor patch <<<"$VERSION"
NEXT_PATCH=$(( ${patch:-0} + 1 ))
NEXT_VERSION="${major:-1}.${minor:-0}.$NEXT_PATCH"
NEXT_BUILD=$(( ${BUILD_NUMBER:-0} + 1 ))

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $NEXT_VERSION" "$INFO_PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $NEXT_BUILD" "$INFO_PLIST"

echo "Lyra $VERSION (build $BUILD_NUMBER) -> $NEXT_VERSION (build $NEXT_BUILD)"
echo "Commit and push Lyra, then run scripts/release.sh (or let CI build it)."
