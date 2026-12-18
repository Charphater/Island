#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
# A newer SDK can expose @State as a macro missing from Command Line Tools.
# Probe before SwiftPM runs so ordinary project errors never trigger a retry.
if [[ -z "${SDKROOT:-}" ]]; then
  check_swiftui() {
    swiftc -typecheck - <<'SWIFT'
import SwiftUI
struct IslandSDKCheck: View {
    @State private var active = false
    var body: some View { Text(active ? "On" : "Off") }
}
SWIFT
  }
  if ! diagnostic="$(check_swiftui 2>&1)"; then
    printf '%s\n' "$diagnostic" >&2
    default="$(xcrun --sdk macosx --show-sdk-path)"
    sdk_dir="$(dirname "$default")"
    while IFS= read -r candidate; do
      [[ -d "$candidate" && ! "$candidate" -ef "$default" && ! -L "$candidate" ]] || continue
      if SDKROOT="$candidate" check_swiftui >/dev/null 2>&1; then
        export SDKROOT="$candidate"
        printf 'Using compatible SwiftUI SDK: %s\n' "$SDKROOT" >&2
        break
      fi
    done < <(printf '%s\n' "$sdk_dir"/MacOSX[0-9]*.sdk | sort -Vr)
    if [[ -z "${SDKROOT:-}" ]]; then
      echo 'No compatible SwiftUI SDK found. Update Command Line Tools or select a compatible Xcode or SDKROOT.' >&2
      exit 1
    fi
  fi
fi
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/Island.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swift Design/Icon.swift "$STAGE/Island.iconset"
iconutil -c icns "$STAGE/Island.iconset" -o "$APP/Contents/Resources/Island.icns"
if [[ "${1:-}" == "--universal" ]]; then
  for arch in arm64 x86_64; do
    args=(-c release --triple "$arch-apple-macosx13.3")
    swift build "${args[@]}"
    cp "$(swift build "${args[@]}" --show-bin-path)/Island" "$STAGE/$arch"
  done
  lipo -create "$STAGE/arm64" "$STAGE/x86_64" -output "$APP/Contents/MacOS/Island"
  lipo "$APP/Contents/MacOS/Island" -verify_arch arm64 x86_64
else
  swift build -c release
  cp "$(swift build -c release --show-bin-path)/Island" "$APP/Contents/MacOS/Island"
fi
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Island</string>
<key>CFBundleIdentifier</key><string>local.island.mac</string>
<key>CFBundleIconFile</key><string>Island.icns</string>
<key>CFBundleName</key><string>Island</string>
<key>CFBundleDisplayName</key><string>Island</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.1</string>
<key>CFBundleVersion</key><string>101</string>
<key>LSMinimumSystemVersion</key><string>13.3</string>
<key>LSUIElement</key><true/>
<key>NSBluetoothAlwaysUsageDescription</key><string>Check battery levels for your selected Bluetooth headphones.</string>
<key>NSCalendarsUsageDescription</key><string>Show the next calendar event and its meeting link in Island.</string>
<key>NSCalendarsFullAccessUsageDescription</key><string>Read upcoming calendar events and display the next meeting link. Island never edits events.</string>
<key>LSFileQuarantineEnabled</key><true/>
<key>NSAudioCaptureUsageDescription</key><string>Island measures music levels for the animated bars. Audio is never saved or sent anywhere.</string>
<key>NSAppleEventsUsageDescription</key><string>Island reads artwork and controls playback for the music player you connect.</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
xattr -cr "$APP"
# Set ISLAND_SIGNING_IDENTITY to a stable signing identity for subsequent updates.
identity="${ISLAND_SIGNING_IDENTITY:--}"
codesign --force --timestamp=none --sign "$identity" "$APP"
codesign --verify --strict "$APP"
ditto --norsrc "$APP" "$PWD/Island.app"
APP="$PWD/Island.app"
xattr -d com.apple.FinderInfo "$APP" 2>/dev/null || true
printf '\nBuilt: %s\nRun: open "%s"\n' "$APP" "$APP"
