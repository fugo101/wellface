[One sentence introducing this version of Wellface.]

## What's new

- [A change the wearer will notice.]

<!-- If the face changed visibly, add screenshots at the release tag.
![DESCRIPTION](https://github.com/fugo101/wellface/blob/vVERSION/SCREENSHOT?raw=true)
-->

## Supported devices

| Device | File | Status |
|---|---|---|
| [Device name] | `wellface-<device>.prg` | [Status from Device support] |

## Install (sideload over USB)

1. Download the PRG for your device and `SHA256SUMS` into the same folder. Check it from that folder with `shasum -a 256 -c SHA256SUMS --ignore-missing` on macOS or `sha256sum -c SHA256SUMS --ignore-missing` on Linux. If your device is marked experimental, its file is untested on hardware.
2. Fully quit Garmin Express and connect the watch by USB.
3. Copy the PRG into `GARMIN/Apps`. Use File Explorer on Windows. On macOS, use an MTP client such as OpenMTP and quit it after copying.
4. Unplug the watch. It installs Wellface and removes the PRG from `Apps`.
5. Pick Wellface in the watch-face list. Menu names may differ slightly.

## Upgrading

Copy the new PRG the same way. It replaces the old face.

## Uninstall

In Garmin Express, open the watch's Connect IQ apps, find the watch faces and remove Wellface. Menu names may differ slightly. The phone app may be unable to remove a sideloaded face.

## Good to know

- A sideloaded face has no settings page in the phone app. The theme is chosen at build time. See the [build guide](https://github.com/fugo101/wellface/blob/vVERSION/docs/build.md).
- Updates are manual. Watch the repository's releases for new versions.
