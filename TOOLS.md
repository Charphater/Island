# Island 1.0

Hover over the top center of any display and choose **Tools** (the grid on the right). Use the back arrow to return to the grid. Closing the panel stops live views such as the system monitor and synced lyrics.

![Island Tools](tools.png)

## First things to try

1. **Power** shows the Mac’s charge and macOS time estimate when available. Plug in your charger to check the estimate. An estimate can take several minutes to appear.
2. **AirPods** shows the current output device. Switch the audio output to AirPods to see a connection banner. Select **Check battery** to read the Bluetooth information available to System Information. **On connect** opts into a check when the default output changes to a device named AirPods. Renamed headphones may need a manual check. Missing case or earbud readings stay blank.
3. **Levels** changes the system output volume on devices that support it. Try a volume key while Island is closed. The display slider controls a compatible Apple backlight. When marked **Software dimming**, it darkens a single display under the pointer with a click-through layer. Set it to 100% or quit Island to clear it. It does not replace macOS brightness key handling.
4. **Calendar** requests access when you click **Connect Calendar**. It finds ongoing and upcoming timed events within seven days. It skips declined, canceled and all-day events. **Join** opens a recognized HTTPS meeting link and starts the meeting timer.
5. **Meeting** sends app shortcuts to Zoom, Teams or Google Meet. Choose your client and leave the meeting window in front. Meet requires a supported browser with “Meet” in the window title. Confirm the mic and camera state in the meeting app. Meeting duration can also be started or stopped manually.
6. **Downloads** accepts a copied HTTPS link. Choose **Paste link**, confirm a new destination, then check progress or cancel. Unknown file sizes give indeterminate progress. The download icon appears in the collapsed notch when music and timers are idle. **Downloads** opens the default folder. Island does not track transfers initiated by browsers.
7. **Clipboard** starts disabled each launch. Select **Start history**, then copy text or small images. Click an item to copy it again. The ten newest entries stay in memory until cleared or quit. Items marked as concealed, transient or sensitive are skipped. Unmarked secrets can still appear. Stop history before copying private information.
8. **System** samples CPU, estimated active, wired and compressed RAM, Ethernet/Wi-Fi throughput and the macOS thermal state every two seconds while visible. This is not a temperature in degrees.
9. **Launch** pins an app or a copied HTTPS URL. Click to open and right-click to unpin. URLs are saved locally, so avoid links with private access tokens.
10. **Lyrics** uses your own timed LRC text file. Play a song in Spotify or Music, choose **Load LRC**, and select a UTF-8 file under 512 KB. Example lines are `[00:02.30]First line` and `[00:05.00]Second line`. Lyrics stay in memory for the session. Playback position is checked every five seconds while playing with lyrics visible. Allow Automation if prompted.

## Focus

Create a shortcut called **Island Focus** in Shortcuts. Add **Set Focus**, select **Toggle** and **Do Not Disturb**. Add **Get Current Focus**, then an **If** that outputs the text **On** for Do Not Disturb and **Off** otherwise. Return that text as the shortcut result. In Island, choose **Tools → Focus → Run Island Focus**. The indicator reflects the most recent shortcut result. Changes made elsewhere are not monitored.

## iPhone

Connect your iPhone by USB, unlock it and choose **Tools → iPhone → Refresh**. The USB check looks for an iPhone product name. Battery reporting is optional and separate. In Shortcuts on the phone, use **Get Battery Level**, place the percentage number in a **Text** action and save it as a plain text file in iCloud Drive. Enable overwrite and use a personal automation to refresh the file on charger changes if desired. On the Mac select **Battery file…** and choose that file. Island shows the reading with its modification time. **Forget** removes the saved path.

## Appearance and updates

Click the menu bar capsule and open **Island Settings…**. Width applies to displays without a notch. Tint and motion apply on every display. Restoring appearance leaves activity data alone.

Starting with 1.0.2, Island checks GitHub at launch and every 24 hours while running. Both checks and automatic installation are enabled by default. Previously saved choices are respected. In **Island Settings → Updates**, switch off automatic installation to review releases first, or turn off checks and use **Check Now** manually. If an older copy has automatic checks off, install the latest release manually to get the new defaults. The app must be called Island.app in Applications or your user Applications folder. It only accepts a newer three-part release tag and an Island.dmg asset with matching version, bundle identifier and signing certificate. Starting with 1.0.3, Island restarts automatically after a successful installation. A running or paused countdown delays the restart until it finishes or you reset it. If the new copy cannot open, the old one stays running and asks you to reopen it manually. A source build with ad-hoc signing must be rebuilt manually. No release is uploaded by building the disk image.

[Uninstall Island](UNINSTALL.md)
