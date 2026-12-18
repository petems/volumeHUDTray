# volumeHUDTray

[![ci](https://github.com/petems/volumeHUDTray/actions/workflows/ci.yml/badge.svg)](https://github.com/petems/volumeHUDTray/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/petems/volumeHUDTray?sort=semver)](https://github.com/petems/volumeHUDTray/releases/latest)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A big volume HUD for the middle of your screen, plus a volume indicator in the menu bar. For macOS Tahoe and later, built on Danny Stewart's [volumeHUD](https://github.com/dannystewart/volumeHUD).

Website: <https://petems.github.io/volumeHUDTray/>

<p align="center">
  <img src="site/images/hud-demo.gif" alt="volumeHUDTray: a large volume HUD in the middle of the screen, stepping down and back up" width="720">
</p>

## Why this exists

macOS Tahoe got rid of the volume HUD we'd all had for about 25 years and replaced it with a little slider up in the top-right corner. It's small, it's easy to miss, and it's gone again before you've worked out where to look.

[Danny Stewart](https://github.com/dannystewart) fixed that with [volumeHUD](https://github.com/dannystewart/volumeHUD), which brings the classic HUD back and hides Apple's one. It's great. I just wanted two more things from it.

First, a HUD I can see from across the desk. Even the classic 200pt square looks a bit lost on a big monitor, so volumeHUDTray defaults to roughly the size of a CD case (yes, really, about 12.5 cm) slap in the middle of the screen.

Second, the volume and mute state on screen all the time, so I don't have to tap a key to check. That's the "Tray" bit: a menu bar item with the current level, which turns into a red MUTED badge when you're muted.

Danny's been clear that volumeHUD is a personal project and he doesn't take PRs or feature requests. That's completely fair (it's his app, not a support contract). So rather than pester him, I forked it, gave it a new name and its own releases, and made sure it won't fight with volumeHUD if you've got both installed.

## What it does

The HUD comes in four sizes. Each one is laid out properly at that size instead of being blown up from the 200pt version, so nothing goes blurry.

| Size | How big |
| --- | --- |
| Classic | 200pt, same as upstream |
| Large | 35% of the screen's shorter side |
| CD Case (the default) | A real ~12.5 cm square if your display reports its physical size, otherwise 55% of the screen |
| Massive | 80% of the screen, for when you *really* need to know the volume |

<p align="center">
  <img src="site/images/hud-sizes.gif" alt="The HUD cycling through its four sizes: Classic, Large, CD Case and Massive" width="720">
</p>

You can put it in the centre or down at the bottom where the old one used to live, and change how see-through it is and how long it hangs around. There's a preview button too, so you're not mashing the volume keys while you try settings out.

The menu bar item shows a speaker icon and the percentage, or just one of those, or nothing at all if you'd rather. Muting turns it into a red MUTED pill that's hard to miss. Outputs with a fixed volume, like HDMI, show a dash. Click it for a volume slider, mute, an output device picker, the HUD preview and Settings, or Option-click to toggle mute straight away.

Everything else is Danny's work and behaves just like it does in volumeHUD: hiding the system HUD, the Modern glass and Classic styles, the optional brightness HUD and launch at login.

## Install

```bash
brew install --cask petems/tap/volumehudtray
```

If you'd rather skip Homebrew, grab the DMG from the [latest release](https://github.com/petems/volumeHUDTray/releases/latest) and drag VolumeHUDTray.app into Applications. Releases are signed and notarized, so Gatekeeper shouldn't moan at you.

You'll need macOS 26 (Tahoe) or later.

To uninstall, run `brew uninstall --cask volumehudtray` (add `--zap` to clear out the preferences too).

## Using it

Launch it and press your volume keys. The HUD pops up in the middle of the screen. The menu bar item keeps up whenever the volume changes, whether that's from the keys, Control Center, your AirPods or some other app.

If you've hidden the menu bar item, you can still get to Settings by opening the app again while it's running, same as upstream.

### If the menu bar item goes missing

If you use Thaw, Ice or Bartender, there's a fair chance volumeHUDTray starts out in the hidden section. On a notched MacBook with a busy menu bar, you might not see it at all. Open your menu bar manager and drag it somewhere visible.

It's saved against a fixed identifier now, so it should stay put. An earlier build put the live volume in the item's accessibility description, so every time the volume changed, Thaw decided it was a brand new item and shoved it back into the hidden section. Not ideal. There are still a few rough edges here, and they're tracked in [#4](https://github.com/petems/volumeHUDTray/issues/4).

## Permissions

It asks for two, and you can say no to both.

Device Control and Data Access (what used to be called Accessibility) lets it intercept the volume keys and hide Apple's HUD. Without it, you get both HUDs at once. You also won't get a HUD when you press a key at 0% or 100%, because the volume doesn't actually change.

Notifications are only used for a "volumeHUDTray started!" message when you launch it by hand. Turn them off if that gets on your nerves.

## Troubleshooting

Nine times out of ten, weird behaviour is a stale permission grant. Reset it like this:

```bash
pkill -x VolumeHUDTray
tccutil reset Accessibility com.petems.volumehudtray
tccutil reset ListenEvent com.petems.volumehudtray
open -a VolumeHUDTray
```

Then turn Device Control and Data Access back on in System Settings → Privacy & Security. If macOS says the app needs a restart, quit it and open it again.

## What's next

Things I'd like to add, tracked under the [`roadmap`](https://github.com/petems/volumeHUDTray/issues?q=is%3Aissue+is%3Aopen+label%3Aroadmap) label:

- Show the HUD on every display at once ([#3](https://github.com/petems/volumeHUDTray/issues/3)). Right now it only shows on one, which is annoying with a laptop and a monitor.
- Sort out the Thaw, Ice and Bartender weirdness properly ([#4](https://github.com/petems/volumeHUDTray/issues/4)).
- Catch up with upstream volumeHUD 4.1.0 ([#5](https://github.com/petems/volumeHUDTray/issues/5)).
- Scroll on the menu bar item to change the volume ([#6](https://github.com/petems/volumeHUDTray/issues/6)).
- Show whether your microphone is muted, too ([#7](https://github.com/petems/volumeHUDTray/issues/7)).

Found a bug or got an idea? [Open an issue](https://github.com/petems/volumeHUDTray/issues).

## Alternatives

volumeHUDTray is very much built around what I wanted, so it might not be your cup of tea. Here are some others worth a look:

| App | What it does | Price |
| --- | --- | --- |
| [volumeHUD](https://github.com/dannystewart/volumeHUD) | The original. Classic-sized volume and brightness HUDs, and it hides the system one. | Free, MIT |
| [VolumeGrid](https://github.com/euxx/volume-grid) | Brings back the classic 16-tile HUD. | Free |
| [Pre-Tahoe UI](https://github.com/SeungjH/pre-tahoe-ui) | Centred volume and brightness indicators, pre-Tahoe style. | Free |
| [SlimHUD](https://github.com/AlexPerathoner/SlimHUD) | Thin bars on the edge of the screen for volume, brightness and keyboard backlight. | Free, GPL-3.0 |
| [Hudlum](https://manytricks.com/hudlum/) | A customisable volume indicator. It shows up alongside Apple's instead of replacing it. | Paid |
| [Notchy](https://notchy.dev/mac-volume-hud/) | Puts volume and brightness in the notch. | Paid |
| [MonitorControl](https://github.com/MonitorControl/MonitorControl) | Brightness and volume for external displays, using the native OSD. | Free |

## Building from source

You'll need Xcode 26 or later.

```bash
make debug     # ad-hoc signed Debug build, no Apple identity needed
make build     # Release build, signed with a "Developer ID Application" identity
make install   # build Release and copy it to /Applications
make help      # everything else
```

A few things that aren't obvious:

- The app and executable are called `VolumeHUDTray` with a capital V on purpose (yes, it's a bit of a hack). Upstream volumeHUD won't start if `pgrep -f volumeHUD` finds a process from another bundle, and that match is case-sensitive. So if you run both, also don't run this one from a folder with `volumeHUD` in its name.
- Release builds are signed with a Developer ID, so macOS remembers the Accessibility grant between rebuilds. Debug builds are ad-hoc signed, and macOS may ask you to grant it again every time.
- Bundle IDs are `com.petems.volumehudtray` for Release and `com.petems.volumehudtray.debug` for Debug.

### Releasing

Push a `vX.Y.Z` tag. The [release workflow](.github/workflows/release.yml) builds a universal app, signs and notarizes it, puts the DMG on GitHub Releases and updates the cask in [petems/homebrew-tap](https://github.com/petems/homebrew-tap). To build the same DMG on your own Mac, run `make release VERSION=X.Y.Z`. The notarization options are at the top of [`scripts/release.sh`](scripts/release.sh).

## Credits

Most of the code here is [Danny Stewart's](https://github.com/dannystewart), from [volumeHUD](https://github.com/dannystewart/volumeHUD), used under the MIT License. All the clever stuff is his. I've mostly made it bigger and stuck it in the menu bar. If you find it useful, [buy Danny a coffee](https://www.buymeacoffee.com/dannystewart).

My changes are by [Peter Souter](https://github.com/petems). Both copyright notices are in [LICENSE](LICENSE), and the original file headers are still there.

## License

[MIT](LICENSE)
