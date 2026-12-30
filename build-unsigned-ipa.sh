#!/bin/bash
set -Eeuo pipefail

# Build Juno GPS for physical iOS devices and package an explicitly unsigned IPA.
# Run on macOS with Xcode 15+ and the iOS 17+ SDK installed.

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$ROOT_DIR/JunoGPS.xcodeproj"
SCHEME="JunoGPS"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/build-output}"
DERIVED_DATA="$OUT_DIR/DerivedData"
ARCHIVE_PATH="$OUT_DIR/JunoGPS.xcarchive"
APP_PATH="$DERIVED_DATA/Build/Products/Release-iphoneos/Juno GPS.app"
IPA_PATH="$OUT_DIR/JunoGPS.ipa"
LOG_PATH="$OUT_DIR/JunoGPS-build.log"

mkdir -p "$OUT_DIR"
: > "$LOG_PATH"

fail() { echo "ERROR: $*" | tee -a "$LOG_PATH" >&2; exit 1; }

[[ "$(uname -s)" == "Darwin" ]] || fail "This script requires macOS and Apple's Xcode toolchain."
command -v xcodebuild >/dev/null 2>&1 || fail "xcodebuild not found. Install Xcode and its command-line tools."
command -v xcrun >/dev/null 2>&1 || fail "xcrun not found. Select a full Xcode installation."
[[ -d "$PROJECT" ]] || fail "Project not found: $PROJECT"

{
  echo "Juno GPS unsigned device build"
  date
  xcodebuild -version
  xcrun --sdk iphoneos --show-sdk-version
  echo "Project: $PROJECT"
  echo "Scheme: $SCHEME"
  echo "Bundle: com.juno.gps"
  echo "Deployment: iOS 17.0"
} | tee -a "$LOG_PATH"

# Validate scheme discovery before compiling.
xcodebuild -list -project "$PROJECT" 2>&1 | tee -a "$LOG_PATH"

# Build for arm64 iPhone/iPad devices. Signing is explicitly disabled; this is not
# an installable signed distribution artifact.
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY='' \
  clean build 2>&1 | tee -a "$LOG_PATH"

[[ -d "$APP_PATH" ]] || fail "Build command completed but expected app bundle was not found: $APP_PATH"

# Check the compiled app's embedded metadata.
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Info.plist" | grep -Fx 'com.juno.gps' >/dev/null || fail "Unexpected bundle identifier in built app."
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_PATH/Info.plist" | grep -Fx '1.0.0' >/dev/null || fail "Unexpected app version in built app."
/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_PATH/Info.plist" | grep -Fx '1' >/dev/null || fail "Unexpected build number in built app."

EXE="$APP_PATH/Juno GPS"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP_PATH/Info.plist")" == "Juno GPS" ]] || fail "CFBundleExecutable is wrong."
[[ -x "$EXE" ]] || fail "App executable is missing."
[[ "$(xcrun lipo -archs "$EXE")" == "arm64" ]] || fail "Executable is not arm64."
xcrun vtool -show-build "$EXE" | tee -a "$LOG_PATH"
xcrun vtool -show-build "$EXE" | grep -E 'platform +IOS$' >/dev/null || fail "Executable was not built for physical iOS."
[[ -f "$APP_PATH/Assets.car" ]] || fail "Compiled asset catalog is missing."

# Produce a standards-shaped IPA: ZIP root contains Payload/Juno GPS.app.
STAGE="$OUT_DIR/ipa-stage"
rm -rf "$STAGE" "$IPA_PATH"
mkdir -p "$STAGE/Payload"
 ditto "$APP_PATH" "$STAGE/Payload/Juno GPS.app"
(
  cd "$STAGE"
  /usr/bin/zip -qry "$IPA_PATH" Payload
)

/usr/bin/unzip -t "$IPA_PATH" | tee -a "$LOG_PATH"
/usr/bin/unzip -Z1 "$IPA_PATH" | grep -Fx 'Payload/Juno GPS.app/Info.plist' >/dev/null || fail "IPA layout verification failed."

{
  echo ""
  echo "BUILD RESULT: SUCCESS (compiled, unsigned)"
  echo "APP: $APP_PATH"
  echo "IPA: $IPA_PATH"
  echo "SIGNING: NONE — this IPA is not directly installable on normal iOS devices."
  shasum -a 256 "$IPA_PATH"
} | tee -a "$LOG_PATH"

echo "Created: $IPA_PATH"
