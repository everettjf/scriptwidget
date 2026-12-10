#!/bin/sh
# Builds an unsigned IPA of the iPhone and iPad app, with its widget and share
# extensions, for people who sign and install it themselves (AltStore,
# Sideloadly or their own developer account). See docs/unsigned-ipa.md.
#
#   ./Scripts/build-unsigned-ipa.sh [--output <directory>] [--source <checkout>]
#
# Writes ScriptWidget-<version>-unsigned.ipa and a .sha256 file next to it.
# --source builds another checkout (for example an older release tag) with
# this script. No certificate and no Apple account are needed: the app and its
# extensions get an ad-hoc signature only, which records the App Group they
# share so that signing tools can carry it over.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
OUTPUT="$ROOT/__Release/IPA"
APP_GROUP=group.everettjf.scriptwidget

while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) OUTPUT=$2; shift ;;
    --source) ROOT=$(CDPATH='' cd -- "$2" && pwd); shift ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "error: unknown option $1" >&2; exit 2 ;;
  esac
  shift
done
case "$OUTPUT" in /*) ;; *) OUTPUT="$PWD/$OUTPUT" ;; esac

PROJECT="$ROOT/iOS/ScriptWidget.xcodeproj"
[ -d "$PROJECT" ] || { echo "error: no iOS project in $ROOT" >&2; exit 1; }
VERSION=$(sed -n 's/^[[:space:]]*MARKETING_VERSION = \([^;]*\);/\1/p' "$PROJECT/project.pbxproj" | sort -u)
[ "$(printf '%s\n' "$VERSION" | wc -l | tr -d ' ')" = 1 ] || { echo "error: the targets disagree on MARKETING_VERSION: $VERSION" >&2; exit 1; }

WORK=$(mktemp -d "${TMPDIR:-/tmp}/scriptwidget-ipa.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

# Signing is switched off for every target, so no certificate, profile or team
# is needed.
xcodebuild archive \
  -project "$PROJECT" \
  -scheme ScriptWidget \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$WORK/ScriptWidget.xcarchive" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= \
  -quiet

APP="$WORK/ScriptWidget.xcarchive/Products/Applications/ScriptWidget.app"
[ -d "$APP" ] || { echo "error: the archive has no ScriptWidget.app" >&2; exit 1; }
ls "$APP"/PlugIns/*.appex >/dev/null 2>&1 || { echo "error: the app has no extensions" >&2; exit 1; }
if find "$APP" -name embedded.mobileprovision | grep -q .; then
  echo "error: the app holds a provisioning profile" >&2
  exit 1
fi

# An ad-hoc signature that records the App Group only. The other capabilities
# (iCloud, HealthKit, HomeKit, push, the shared keychain) belong to the
# original team; a signer adds them when its account allows. Extensions first,
# then the app that contains them.
printf '%s\n' \
  '<?xml version="1.0" encoding="UTF-8"?>' \
  '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
  '<plist version="1.0"><dict>' \
  '<key>com.apple.security.application-groups</key>' \
  "<array><string>$APP_GROUP</string></array>" \
  '</dict></plist>' > "$WORK/entitlements.plist"
for bundle in "$APP"/PlugIns/*.appex "$APP"; do
  codesign --force --sign - --timestamp=none --generate-entitlement-der \
    --entitlements "$WORK/entitlements.plist" "$bundle"
  codesign -d --entitlements - --xml "$bundle" 2>/dev/null | grep -q "$APP_GROUP" ||
    { echo "error: $bundle does not record the App Group" >&2; exit 1; }
  codesign -dv "$bundle" 2>&1 | grep -q 'Signature=adhoc' ||
    { echo "error: $bundle has a signature that is not ad-hoc" >&2; exit 1; }
done

mkdir -p "$WORK/ipa/Payload" "$OUTPUT"
cp -R "$APP" "$WORK/ipa/Payload/"
NAME="ScriptWidget-$VERSION-unsigned.ipa"
rm -f "$OUTPUT/$NAME" "$OUTPUT/$NAME.sha256"
(cd "$WORK/ipa" && ditto -c -k --sequesterRsrc --keepParent Payload "$OUTPUT/$NAME")
(cd "$OUTPUT" && shasum -a 256 "$NAME" > "$NAME.sha256")

echo "$OUTPUT/$NAME"
ls "$APP/PlugIns"
cat "$OUTPUT/$NAME.sha256"
