#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/checks
swiftc Sources/Island/IslandOutline.swift Sources/Island/ScreenLayout.swift Tests/IslandTests/ScreenLayoutTests.swift -o .build/checks/layout-tests
.build/checks/layout-tests
swiftc Sources/Island/BandMeter.swift Tests/IslandTests/MeterTests.swift -o .build/checks/meter-tests
.build/checks/meter-tests
swiftc Sources/Island/Battery.swift Tests/IslandTests/BatteryTests.swift -o .build/checks/battery-tests
.build/checks/battery-tests
swiftc Sources/Island/Countdown.swift Tests/IslandTests/CountdownTests.swift -o .build/checks/countdown-tests
.build/checks/countdown-tests
swiftc Sources/Island/FileShelf.swift Tests/IslandTests/ShelfTests.swift -o .build/checks/shelf-tests
.build/checks/shelf-tests
swiftc Sources/Island/SpotifyArtwork.swift Tests/IslandTests/SpotifyArtworkTests.swift -o .build/checks/spotify-artwork-tests
.build/checks/spotify-artwork-tests
swiftc Sources/Island/{IncomingCall,NotificationBanner,NotificationMonitor,IslandOutline,ScreenLayout,IslandState,Battery,FileShelf}.swift Tests/IslandTests/NotificationTests.swift -o .build/checks/notification-tests
.build/checks/notification-tests
swiftc Sources/Island/{LyricsStrip,AppControls,NowPlaying,SpotifyArtwork,CalendarStrip,MeetingStrip,PhoneStrip,AirPods,NotificationBanner,ClipboardStrip,Updates}.swift Tests/IslandTests/UtilityTests.swift -o .build/checks/utility-tests
.build/checks/utility-tests

# Exercise Launch Services with two instances of a temporary app.
(
    stage="$(mktemp -d)"
    trap 'rm -rf "$stage"' EXIT
    contents="$stage/RestartTest.app/Contents"
    mkdir -p "$contents/MacOS"
    cat > "$contents/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.island.restart-test.$(uuidgen)</string>
<key>CFBundleExecutable</key><string>RestartTest</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
    swiftc Sources/Island/Updates.swift Tests/IslandTests/RelaunchTests.swift -o "$contents/MacOS/RestartTest"
    codesign --force --sign - "$stage/RestartTest.app"
    "$contents/MacOS/RestartTest" --test-parent
)
