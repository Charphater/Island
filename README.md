# Island

A native menu bar app for macOS. Hover over the black notch to control music, start a timer, switch apps or put a file aside. Move away to collapse it. Island stays visible across Spaces and leaves the keyboard with the app you’re using.

**[Download Island for Mac (.dmg)](https://github.com/Charphater/Island/releases/download/v1.0.4/Island.dmg)** · [Release notes and checksum](https://github.com/Charphater/Island/releases/tag/v1.0.4)

For Apple silicon and Intel Macs running macOS 13.3 or later. Open the disk image, drag **Island** to **Applications**, eject the image, then open Island from Applications. This build is locally signed and has not been notarized by Apple, so macOS may block the first launch.

**Updates** — Starting with 1.0.2, Island checks GitHub at launch and daily and automatically installs verified updates by default. Starting with 1.0.3, Island restarts itself after installing an update. Older versions need one last manual restart. Change either setting in **Island Settings → Updates**. Island respects saved opt-outs. If your older copy has checks off, download this version once to upgrade.

[Explore the 12 tools](TOOLS.md) · [Build on your Mac](#build-on-your-mac) · [Uninstall Island](UNINSTALL.md)

![Island showing a countdown and playback controls](preview.png)

## Build on your Mac

You need macOS 13.3 or later and Swift 6 from Xcode or Apple's Command Line Tools. Island uses SwiftUI and AppKit with no third-party packages.

```sh
git clone https://github.com/Charphater/Island.git
cd Island
bash build.sh
open Island.app
```

If the default SDK cannot compile SwiftUI, the build tries other installed macOS SDKs. Set SDKROOT to override this selection.

Quit Island before rebuilding. To keep it, move Island.app into Applications and open that copy. Click the notch for Settings → Launch at Login or Quit. Run `bash test.sh` for the standalone checks.

The default build uses local ad-hoc signing. macOS may ask for permissions again after rebuilding. To keep a consistent identity, set `ISLAND_SIGNING_IDENTITY` to your own signing certificate fingerprint before building.

## Package for Intel and Apple silicon

Run `bash package.sh` to build both architectures and create a verified `Island.dmg` with an Applications shortcut. Open the image and drag Island into Applications. For releases, keep the same signing identity across builds. The script does not notarize the image. A local signature does not establish Apple trust on other Macs.

## Try it

- **Music** — Start Spotify or Music, hover over Island and choose the music note. Click a player to connect. The white bars respond to five frequency bands on macOS 14.2 or later when audio capture is available.
- **Timer** — Choose a preset, adjust the minutes and press play. The countdown stays visible in the notch. Quitting Island cancels the timer.
- **Files** — Drag files onto the notch and drag them out later. The shelf stores paths locally. Removing a reference leaves the original intact. Moving the original can break the reference.
- **Apps** — Switch between recent apps, hide an app or send standard shortcuts to the foreground window. Supported browsers also offer navigation and tab controls.
- **Battery** — Connect a charger or preview the alerts in Settings. Low battery alerts appear at 20%, 10% and 5%.
- **Notifications** — Choose Settings → Preview Notification. Mirror Notifications shows a four-second copy of accessible macOS banners. Use Hide Notification Text to conceal message text and caller names.
- **Incoming calls** — Choose Settings → Preview Incoming Call. Island recognizes some English and Hungarian call banners and Apple call panels. The green card lasts up to eight seconds. The × dismisses only the card. Use macOS to answer or decline.

## Permissions and limits

Accessibility enables shortcuts and reading the active window title. Automation lets Island talk to the music player you choose. System audio access powers the visualizer. The meter processes audio locally without saving samples. If Spotify artwork is missing, Island can send the public track ID to Spotify’s oEmbed service to fetch a cover. Local file paths stay on your Mac.

With Accessibility granted, Mirror Notifications is enabled by default. Turn it off in Settings to disconnect both notification and call observers. Island keeps recent banner identifiers in memory for deduplication and saves no message history. macOS still shows the original alerts. Focus, custom windows, language and the Accessibility layout can affect detection. Hidden text limits call recognition to exposed controls. Live calls have not been verified.

Orange and green dots reflect microphone and camera activity reported by macOS. These are supplemental indicators and may differ from the system indicators, especially with virtual devices. Each display gets a centered Island with independent hover. Music, the timer and the file shelf are shared. On MacBooks with a camera housing, the collapsed Island matches the physical notch width. Activity appears beneath the camera and expanded controls widen only below the notch. Physical notch geometry has been tested with simulated layouts only.

Built with Swift Package Manager and tested on Apple silicon. This repository provides source code for local builds.
