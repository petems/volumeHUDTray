> Historical design notes from when this project was called volumeHUD-PS. Kept for context; the README is current.

# Plan: volumeHUD-PS, a huge volume overlay plus a menu bar indicator, forked from dannystewart/volumeHUD

## Context
Since macOS Tahoe (26), and still on this Mac's macOS 27.2.1, the volume overlay is a small slider in the top-right corner. You want:
1. A volume overlay in the middle of the screen that is **much bigger than the classic one**, roughly the size of a CD case relative to the screen.
2. A clear menu bar item that shows the current volume and makes mute obvious at a glance.

There's no native setting for either (see "Native options" at the end). We'll build on [dannystewart/volumeHUD](https://github.com/dannystewart/volumeHUD). It's MIT-licensed and actively maintained (last push 2026-12-08). It already:
- reads volume through CoreAudio (`Services/VolumeMonitor.swift`)
- intercepts the volume keys to hide Apple's overlay (`Services/MediaKeyInterceptor.swift`)
- has Classic and Modern overlay styles (`UI/ClassicHUD.swift`, `UI/ModernHUD.swift`)
- handles screen selection, open-at-login and settings.

What it doesn't have: a menu bar item (its settings window only opens when you launch the app a second time), and any way to resize the overlay. It's fixed at 200pt and sits 140pt from the bottom of the screen.

The local repo `~/projects/mac-volume-fullscreen` is empty (`master`, no commits, no remote). It will be renamed to `~/projects/volumeHUD-PS`.

## Step 1: Set up the repo
1. `mv ~/projects/mac-volume-fullscreen ~/projects/volumeHUD-PS`
2. Bring in the upstream code with its history, so later upstream fixes can be merged in:
   `git remote add upstream https://github.com/dannystewart/volumeHUD.git && git fetch upstream && git checkout -B master upstream/main`
3. Add `docs/PLAN.md`, a copy of this plan, so the plan lives in the repo.
4. No GitHub repo gets created or pushed unless you ask. If you want one later: `gh repo create volumeHUD-PS --private --source . --push`.

## Step 2: Rebrand so it can't clash with upstream
- Xcode project and target: change the product name to `volumeHUD-PS`. Change the bundle IDs from `com.dannystewart.volumehud{,.debug,.mas}` to `com.petesouter.volumehud-ps{,.debug}`. This keeps its Accessibility permission separate from any installed copy of upstream.
- Set `DEVELOPMENT_TEAM` to your team ID, not upstream's `PL2FTGT24W`. Keep the "Apple Development" signing identity. A stable identity stops macOS forgetting the Accessibility permission on every rebuild.
- Remove the Sandbox/MAS scheme. It can't hide Apple's overlay anyway.
- Point `Services/UpdateChecker.swift` away from `dannystewart/volumeHUD/releases`, or turn it off. Otherwise the app would offer to "update" to upstream.
- README: add "Fork of dannystewart/volumeHUD (MIT)" with credit. Keep `LICENSE` and the per-file headers.

## Step 3: Make the overlay big, sized relative to the screen
**Size model.** Add `UI/HUDSizing.swift`:
- `enum HUDSize: String { classic, large, cdCase, massive }`, stored as `@AppStorage("hudSize")`. Default is `cdCase`.
- `func hudSide(for screen: NSScreen) -> CGFloat` returns the overlay's side length in points:
  - `classic` = 200pt (upstream behaviour)
  - `large` = 35% of the screen's shorter side
  - `cdCase` = **a real ~12.5cm square.** Points per mm come from `CGDisplayScreenSize(displayID)` (physical mm) and `screen.frame`. If the display reports 0mm, as some external displays do, fall back to 55% of the shorter side.
  - `massive` = 80% of the shorter side
  - Every size is capped at 85% of the visible height, so it never covers the menu bar.
- `scale = hudSide / 200`. The upstream layout was designed at 200pt, so every measurement gets multiplied by this.

**Scale the layout properly, not with `.scaleEffect`.** Bitmap scaling would blur the glass background and the segment bars at 4–5× size.
- `UI/ModernHUD.swift`: turn the `ModernHUDMetrics` constants (size, cornerRadius, icon sizes and font size, centre Y positions) into values computed from `scale`. Pass `scale` into `ModernHUDView` and `ModernHUDValueBars`.
- `UI/ClassicHUD.swift`: do the same for `hudSize`, `iconSize`, the fixed spacers, and the bar width and height (7.5pt).
- `UI/HUDView.swift`: change `HUDStyle.windowSize` and `windowPadding` into functions of `scale`. Thread `scale` through `HUDView` and `HUDPresentationView`.

**Window and position** (`UI/HUDController.swift`):
- `updateWindowPosition(for:)` already picks the target screen. Work out `scale` from that screen and size the window from it.
- **Centre** the overlay on the screen instead of placing it `140pt from the bottom`. Add `@AppStorage("hudPosition")` with two choices: centre (default) or bottom (upstream's original spot).
- `createHUDWindow()` and the `NSHostingView` frame currently hard-code 200: use the computed size.
- A different screen means a different scale, so rebuild the hosting view when the scale changes. Do this the same way it's already rebuilt when the style changes (`lastShownStyle`), adding a `lastShownScale` check.
- At this size the overlay covers a lot of the screen, so:
  - keep `ignoresMouseEvents = true` (already set)
  - add an `hudOpacity` setting (default 0.9)
  - add an `hudTimeout` setting, defaulting to 1.1s as upstream. The hard-coded `1.1` in `scheduleHideTimer()` becomes a setting.

**Settings** (`UI/SettingsView.swift` → `AppearanceSection`): add a Size picker (Classic / Large / CD case / Massive), a Position picker, an Opacity slider, a Duration slider, and a **"Preview"** button that calls `HUDController.showVolumeHUD` with the current volume.

## Step 4: Menu bar volume indicator (new)
Add `UI/StatusItemController.swift`, an `NSStatusItem`, created in `AppDelegate` (`VolumeHUDApp.swift`):
- **It doesn't add another CoreAudio listener.** It subscribes to the same callback in `VolumeMonitor` that currently calls `hudController.showVolumeHUD(volume:isMuted:)`. So it updates for every change: keys, Control Center, AirPods, other apps.
  - That callback only fires when something changes, so the item also reads the current volume once at launch.
  - It also updates when the output device changes.
- **Normal:** an SF Symbol plus the level in fixed-width digits, e.g. `speaker.wave.2.fill 45%`. The symbol shows wave 1/2/3 by level, and `speaker.fill` at 0%.
- **Muted:** red `speaker.slash.fill` and the bold text **MUTED**, on a red pill background (drawn as a custom `NSImage`). It must look obviously different from 0%.
- **Fixed-volume device** (e.g. HDMI): a greyed icon and `—`.
- Style setting (`@AppStorage("menuBarStyle")`): icon + %, icon only, % only, or hidden. "Hidden" keeps upstream's launch-again-to-open-settings behaviour.
- Clicking opens a menu:
  - volume slider (an `NSSlider` in a custom `NSMenuItem` view)
  - "Mute" toggle
  - output-device list, if `VolumeMonitor` exposes it. Otherwise this comes later.
  - "Show Preview"
  - "Settings…" (opens the existing `SettingsWindowController`)
  - "Quit"
- Option-click toggles mute.
- Setting the volume and mute from the menu: if `VolumeMonitor`/`MediaKeyInterceptor` already has setter helpers, reuse them. Otherwise add `setVolume(_:)` and `toggleMute()` to `VolumeMonitor` using `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` and `kAudioDevicePropertyMute`.

## Critical files
- `volumeHUD.xcodeproj/project.pbxproj`: name, bundle IDs, team, schemes
- `volumeHUD/UI/HUDController.swift`: size, centring, scale rebuild, timeout
- `volumeHUD/UI/ModernHUD.swift`, `ClassicHUD.swift`, `HUDView.swift`: layout scaled by `scale`
- `volumeHUD/UI/HUDSizing.swift` (new), `volumeHUD/UI/StatusItemController.swift` (new)
- `volumeHUD/UI/SettingsView.swift`: new controls
- `volumeHUD/VolumeHUDApp.swift`: create the status item and connect it to the volume callback
- `volumeHUD/Services/VolumeMonitor.swift`: setters, if missing
- `volumeHUD/Services/UpdateChecker.swift`: retarget or disable
- `README.md`, `docs/PLAN.md`

## Verification
- Build: `xcodebuild -project volumeHUD.xcodeproj -scheme volumeHUD -configuration Debug build`, then launch the built `.app`. SwiftLint and SwiftFormat run through upstream's `.pre-commit-config.yaml`. Install the hooks with `git -c core.hooksPath=.git/hooks pre-commit install`.
- Manual checks:
  1. Press volume up, down and mute. A **CD-case-sized** overlay appears **centred**, with a sharp glass background and bars (no blur), in both Classic and Modern styles. Apple's top-right slider does not appear once Accessibility is granted.
  2. Switch the size between Classic, Large, CD case and Massive with the Preview button. The sizes scale as expected.
  3. Try the built-in display plus an external monitor, with the overlay following the mouse. The size is recalculated for each screen. A display that reports 0mm uses the 55% fallback.
  4. Menu bar: shows `45%` with the right wave icon. Muting shows the red **MUTED** pill straight away, and unmuting restores it. A change from Control Center or AirPods updates it. The menu slider and Option-click work.
  5. Use it over a full-screen app and across Spaces.
  6. The app shows up as **volumeHUD-PS** in Accessibility settings, separate from any upstream install.

## Native options (for reference, no code)
- System Settings → Control Center → Sound → "Always Show in Menu Bar" gives a small speaker icon with level waves and a slash when muted. It has no percentage.
- System Settings → Sound → "Play feedback when volume is changed" plays a click as audio confirmation.
- Nothing native moves or enlarges the overlay ([Apple Discussions](https://discussions.apple.com/thread/256302488), [Lunille](https://lunille.com/blog/macos-tahoe-volume-indicator)).
