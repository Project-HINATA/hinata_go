#!/bin/bash
set -euo pipefail

: "${IOS_BUILD_NAME:?}"
: "${IOS_BUILD_NUMBER:?}"
: "${IOS_ASC_KEY_ID:?}"
: "${IOS_ASC_ISSUER_ID:?}"
: "${IOS_ASC_KEY_P8_BASE64:?}"
: "${RUNNER_TEMP:?}"
: "${GITHUB_SHA:?}"

# Reuse the CI's existing ASC key for provisioning as well as upload.
# Never print the key, and remove its temporary copy even on build failure.
umask 077
signing_key_path="$(mktemp "$RUNNER_TEMP/hinata-asc-key.XXXXXX")"
trap 'unlink "$signing_key_path"' EXIT
printf '%s' "$IOS_ASC_KEY_P8_BASE64" | base64 --decode > "$signing_key_path"
signing_args=(
  -allowProvisioningUpdates
  -authenticationKeyPath "$signing_key_path"
  -authenticationKeyID "$IOS_ASC_KEY_ID"
  -authenticationKeyIssuerID "$IOS_ASC_ISSUER_ID"
)

flutter build ios --release --config-only \
  --build-name="$IOS_BUILD_NAME" \
  --build-number="$IOS_BUILD_NUMBER" \
  --dart-define=GIT_COMMIT_HASH="$GITHUB_SHA" \
  --split-debug-info=build/symbols \
  --obfuscate

# Runner-DriverKit builds the USB DriverKit extension and embeds it in the app
# so M-series iPads can use a reader over USB.
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner-DriverKit \
  -configuration Release -destination 'generic/platform=iOS' \
  -xcconfig ios/Flutter/DriverKit.xcconfig \
  -archivePath build/ios/archive/Runner.xcarchive \
  "${signing_args[@]}" archive

app_path=build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app
clip_path="$app_path/AppClips/PRiSM Link.app"
test -d "$clip_path"
dext_path="$app_path/SystemExtensions/moe.neri.hinatago.usbdriver.dext"
# A symlink here means the archive lost the driver.
if [[ ! -d "$dext_path" || -L "$dext_path" ]]; then
  echo "USB driver extension missing from archive" >&2
  exit 1
fi
# App Store Connect rejects a DriverKit extension without a display name.
/usr/libexec/PlistBuddy -c "Print :CFBundleDisplayName" "$dext_path/Info.plist" >/dev/null
for plist_key in CFBundleShortVersionString CFBundleVersion; do
  app_version="$(/usr/libexec/PlistBuddy -c "Print :$plist_key" "$app_path/Info.plist")"
  clip_version="$(/usr/libexec/PlistBuddy -c "Print :$plist_key" "$clip_path/Info.plist")"
  if [[ "$app_version" != "$clip_version" ]]; then
    echo "App Clip $plist_key does not match parent app" >&2
    exit 1
  fi
done

fastlane ios prepare_distribution_profiles

xcodebuild -exportArchive \
  -archivePath build/ios/archive/Runner.xcarchive \
  -exportPath build/ios/ipa \
  -exportOptionsPlist ios/ExportOptions.plist \
  "${signing_args[@]}"

# The App Store build must carry the production DriverKit entitlements, and
# the driver must accept only the reader's approved USB vendor ID (0xF822).
ipa_path="$(find build/ios/ipa -maxdepth 1 -name '*.ipa' -print -quit)"
test -n "$ipa_path"
verify_dir="$(mktemp -d "$RUNNER_TEMP/hinata-ipa.XXXXXX")"
unzip -q "$ipa_path" -d "$verify_dir"
exported_app="$verify_dir/Payload/Runner.app"
exported_dext="$exported_app/SystemExtensions/moe.neri.hinatago.usbdriver.dext"
codesign --verify --deep --strict "$exported_app"
codesign -d --entitlements :- "$exported_app" > "$verify_dir/app.plist" 2>/dev/null
codesign -d --entitlements :- "$exported_dext" > "$verify_dir/dext.plist" 2>/dev/null
entitlement() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$verify_dir/$1.plist" 2>/dev/null || true
}
if [[ "$(entitlement app com.apple.developer.driverkit.communicates-with-drivers)" != "true" ]]; then
  echo "App is missing the DriverKit communicates-with-drivers entitlement" >&2
  exit 1
fi
if [[ "$(entitlement dext com.apple.developer.driverkit)" != "true" ||
      "$(entitlement dext com.apple.developer.driverkit.transport.usb:0:idVendor)" != "63522" ]]; then
  echo "USB driver extension is missing its production DriverKit entitlements" >&2
  exit 1
fi
rm -rf "$verify_dir"
