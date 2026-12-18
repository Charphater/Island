# Uninstall Island

1. If Island is running, click the black notch or the capsule icon in the menu bar. Under **Settings**, turn off **Launch at Login** if it’s checked.
2. Open the menu again and choose **Quit Island**. This stops any active timer.
3. In Finder, open **Applications** and move **Island.app** to the Trash. If you ran it from the project folder, remove **Island.app** from that folder instead. If you kept both copies, remove both.

The file shelf stores references. Removing Island leaves the original files in place.

## Optional cleanup

- To revoke access, open **System Settings → Privacy & Security** and turn off Island wherever it appears, including Accessibility, Automation and system audio recording.
- To erase Island’s preferences and saved shelf paths, run the following command in Terminal after quitting Island. Skip this step if you want to keep your settings for a reinstall.

```sh
defaults delete local.island.mac
```

[Back to Island](README.md)
