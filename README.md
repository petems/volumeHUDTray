# volumeHUDTray

[![ci](https://github.com/petems/volumeHUDTray/actions/workflows/ci.yml/badge.svg)](https://github.com/petems/volumeHUDTray/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/petems/volumeHUDTray?sort=semver)](https://github.com/petems/volumeHUDTray/releases/latest)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A big, centred volume HUD and a menu bar volume indicator for macOS Tahoe and later.

**Website:** <https://petems.github.io/volumeHUDTray/>

<p align="center">
  <img src="site/images/hud-demo.gif" alt="volumeHUDTray: a large volume HUD in the middle of the screen, stepping down and back up" width="720">
</p>

volumeHUDTray is built on [volumeHUD](https://github.com/dannystewart/volumeHUD) by [Danny Stewart](https://github.com/dannystewart). All the hard parts are his: reading the volume through CoreAudio, intercepting the volume keys so Apple's indicator stays hidden, and the HUD designs. This project makes the HUD much bigger and adds a menu bar item. See [Credits](#credits).

## Why this exists

macOS Tahoe swapped the volume HUD people had used for 25 years for a small slider tucked in the top-right corner. Danny's volumeHUD brings the classic HUD back, and it's great. I wanted two more things:

1. **A HUD I can see from across the desk.** Even the classic 200pt square is small on a big monitor. volumeHUDTray defaults to roughly the size of a CD case, centred on the screen.
2. **The volume and mute state at a glance**, without pressing a key to find out. That's the "Tray" part: a menu bar item showing the level, with a red **MUTED** badge you can't miss.

Danny has said volumeHUD is a personal project and doesn't take PRs or feature requests, which is completely fair. So this is a separate project under its own name, with its own releases and Homebrew cask, and it won't clash with an installed copy of volumeHUD.

## Features

- **Four HUD sizes**, all redrawn at full resolution (not upscaled bitmaps):
  - **Classic**: 200pt, as in upstream.
  - **Large**: 35% of the screen's shorter side.
  - **CD Case** (default): a real ~12.5 cm square on displays that report their physical size, otherwise 55% of the screen.
  - **Massive**: 80% of the screen.
- **Position, opacity and duration** settings, with a live preview.
- **Menu bar indicator**: speaker icon plus percentage, or icon only, percentage only, or hidden. Muted shows a red **MUTED** pill. Fixed-volume outputs (such as HDMI) show `—`.
- **Menu bar menu**: volume slider, mute toggle, output device picker, HUD preview, Settings and Quit. **Option-click** the icon to toggle mute.
- Everything upstream volumeHUD does: hides the system HUD, Modern glass and Classic styles, an optional brightness HUD and launch at login.

<p align="center">
  <img src="site/images/hud-sizes.gif" alt="The HUD cycling through its four sizes: Classic, Large, CD Case and Massive" width="720">
</p>

## Install

With [Homebrew](https://brew.sh):

```bash
brew install --cask petems/tap/volumehudtray
```

Or download the DMG from the [latest release](https://github.com/petems/volumeHUDTray/releases/latest) and drag **VolumeHUDTray.app** to Applications. Releases are signed with a Developer ID and notarized by Apple.

volumeHUDTray needs macOS 26 (Tahoe) or later.

To uninstall, run `brew uninstall --cask volumehudtray`. Add `--zap` to remove preferences as well.

## Usage

Launch the app, then use your volume keys. The HUD shows in the middle of the screen, and the menu bar item updates whenever the volume changes, whether that's from the keys, Control Center, AirPods or another app.

- **Click** the menu bar item for the slider, mute, output devices, preview and Settings.
- **Option-click** it to toggle mute.
- **Open the app again** while it's running to open Settings, as in upstream. This works even with the menu bar item hidden.

### Using a menu bar manager (Thaw, Ice, Bartender)

On a busy menu bar, especially on a MacBook with a notch, a new item can land in the hidden section. If you can't see volumeHUDTray, open your menu bar manager and drag it into the visible section. Positions are saved against a fixed identifier, so it should stay there. Known rough edges are tracked in [#4](https://github.com/petems/volumeHUDTray/issues/4).

## Permissions

Both permissions are optional, but recommended:

- **Device Control and Data Access** (formerly Accessibility) lets volumeHUDTray intercept the volume keys and hide Apple's HUD. Without it, the system HUD shows as well, and the HUD can't appear at 0% or 100% when a key press doesn't change the level.
- **Notifications** are used only to confirm the app started after a manual launch.

## Troubleshooting

Most odd behaviour comes from a stale permission grant. To reset:

```bash
pkill -x VolumeHUDTray
tccutil reset Accessibility com.petems.volumehudtray
tccutil reset ListenEvent com.petems.volumehudtray
open -a VolumeHUDTray
```

Then grant **Device Control and Data Access** again in **System Settings → Privacy & Security**. If macOS says the app needs to restart, quit and reopen it.

## Roadmap

Planned work is tracked under the [`roadmap`](https://github.com/petems/volumeHUDTray/issues?q=is%3Aissue+is%3Aopen+label%3Aroadmap) label:

- [#3](https://github.com/petems/volumeHUDTray/issues/3) Show the HUD on every display at once
- [#4](https://github.com/petems/volumeHUDTray/issues/4) Menu bar item gets hidden or moved by Thaw, Ice and Bartender
- [#5](https://github.com/petems/volumeHUDTray/issues/5) Merge upstream volumeHUD 4.1.0
- [#6](https://github.com/petems/volumeHUDTray/issues/6) Scroll on the menu bar item to change the volume
- [#7](https://github.com/petems/volumeHUDTray/issues/7) Show microphone mute state in the menu bar

Ideas and bug reports are welcome in [issues](https://github.com/petems/volumeHUDTray/issues).

## Alternatives

If volumeHUDTray isn't quite what you want, one of these might be:

| App | What it does | Price |
| --- | --- | --- |
| [volumeHUD](https://github.com/dannystewart/volumeHUD) | The original. Classic-sized volume and brightness HUDs, and hides the system one. | Free, MIT |
| [VolumeGrid](https://github.com/euxx/volume-grid) | Brings back the classic 16-tile HUD. | Free |
| [Pre-Tahoe UI](https://github.com/SeungjH/pre-tahoe-ui) | Classic centred volume and brightness indicators. | Free |
| [SlimHUD](https://github.com/AlexPerathoner/SlimHUD) | Slim bars on the edge of the screen for volume, brightness and keyboard backlight. | Free, GPL-3.0 |
| [Hudlum](https://manytricks.com/hudlum/) | A customisable volume indicator. It appears alongside the system one rather than replacing it. | Paid |
| [Notchy](https://notchy.dev/mac-volume-hud/) | Volume and brightness HUD in the notch. | Paid |
| [MonitorControl](https://github.com/MonitorControl/MonitorControl) | Brightness and volume control for external displays, with the native OSD. | Free |

## Building from source

You need Xcode 26 or later.

```bash
make debug     # ad-hoc signed Debug build, no Apple identity needed
make build     # Release build, signed with a "Developer ID Application" identity
make install   # build Release and copy it to /Applications
make help      # everything else
```

A few things that aren't obvious:

- The bundle and executable are named `VolumeHUDTray` with a capital V on purpose. Upstream volumeHUD refuses to start if `pgrep -f volumeHUD` (case-sensitive) finds a process from another bundle, so this app keeps that string out of its process path. For the same reason, if you also run upstream, don't run this app from inside a folder whose name contains `volumeHUD`.
- Release builds are signed with a Developer ID, so the Accessibility grant survives rebuilds. Debug builds are ad-hoc signed, and macOS may ask you to grant it again after each one.
- Bundle IDs are `com.petems.volumehudtray` (Release) and `com.petems.volumehudtray.debug` (Debug).

### Releasing

Push a `vX.Y.Z` tag. The [release workflow](.github/workflows/release.yml) builds a universal app, signs and notarizes it, publishes the DMG to GitHub Releases, and updates the cask in [petems/homebrew-tap](https://github.com/petems/homebrew-tap). To build the same DMG locally, run `make release VERSION=X.Y.Z` (see [`scripts/release.sh`](scripts/release.sh) for the notarization options).

## Credits

volumeHUDTray is a fork of [volumeHUD](https://github.com/dannystewart/volumeHUD) by [Danny Stewart](https://github.com/dannystewart), used under the MIT License. The volume monitoring, key interception, HUD designs and most of the code are his. If you like this app, consider [buying Danny a coffee](https://www.buymeacoffee.com/dannystewart).

Changes in this fork are by [Peter Souter](https://github.com/petems). Both copyright notices are in [LICENSE](LICENSE), and per-file headers are kept.

## License

[MIT](LICENSE)
