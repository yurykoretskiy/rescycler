<p align="center"><img src="docs/images/rescycler-banner.png" width="900" alt="ResCycler. macOS forgets where your external monitor is. ResCycler remembers. Shown next to the real ResCycler menu with its four monitor positions."></p>

<p align="center">A macOS menu bar app to save your preferred display setup, rearrange your external monitor, and cycle display resolutions.</p>

<p align="center"><sub>macOS 14+ · Apple silicon MacBook · one external display · free and open source (MIT)</sub></p>

<p align="center"><img src="docs/images/rescycler-four-positions.gif" width="800" alt="The four positions from the ResCycler menu: left landscape, right landscape, right portrait and left portrait. A green arrow shows the monitor moving with one click, and ResCycler keeps it there."></p>

## How it works

Set the side and orientation once from the menu bar. After every reconnect or restart, it puts the monitor back. No more dragging displays in System Settings.

The shortcut ⌃⌥⌘R cycles through the MacBook resolutions you pick in **Edit preset list…**, or record your own shortcut.

## Install

```sh
brew install yurykoretskiy/tap/rescycler
rescycler
```

<sub>Requires Apple silicon, macOS 14+, Homebrew and Apple Command Line Tools with Swift 6 support. One external display in extended mode; MacBook open. Builds locally; beta not notarized. Turn on Launch at login so your layout also comes back after a restart.</sub>

<details>
<summary><b>Compatibility, testing and privacy</b></summary>
<br>

**Compatibility.** With the built-in display alone, resolution cycling is available. Mirroring, multiple external displays and ambiguous setups disable arrangement changes. Either display may be primary; ResCycler uses their logical desktop dimensions to place the adjoining edges together. Side-only moves preserve rotation, including 270° portrait. On a fresh install, ResCycler reads the current arrangement and waits for your first selection before managing the external monitor. The menu image is rendered from the app’s SwiftUI view with example presets.

**Testing.** All four arrangements were tested on a MacBook with a 1470-point-wide desktop and a 1600 × 900 portable monitor, with each display primary. The checks read back the actual desktop coordinates, rotation and primary display after each change. Side changes preserved 180° and 270° rotation, and resolution cycling from 1470 to 1280 preserved the selected primary screen. Eleven regression tests cover fresh preferences, failed restore attempts, migration, unsupported displays and helper timeouts. Other monitors, docks and physical reconnects remain useful areas for feedback. [Build and testing guide](docs/build-and-test.md)

**Privacy.** Preferences and display configuration stay local. ResCycler reads system shortcut settings for conflict detection and uses a bundled Chrome shortcuts table. The app contains no analytics or account service. Homebrew and Swift Package Manager access the network for build dependencies.

**Installation details.** The formula pins the app and keyboard-shortcut source archives by checksum and obtains displayplacer from Homebrew. The resulting app has a local ad-hoc signature; Apple has not notarized this beta. [Inspect the formula](https://github.com/yurykoretskiy/homebrew-tap/blob/main/Formula/rescycler.rb) · [Fresh Mac installation check](https://github.com/yurykoretskiy/homebrew-tap/actions/workflows/rescycler-install.yml)

</details>

<details>
<summary><b>Update or uninstall</b></summary>
<br>

Quit ResCycler before running `brew upgrade rescycler`, then run `rescycler` again. To remove it, quit the app and run `brew uninstall rescycler`.

</details>

## Feedback

[Report an issue](https://github.com/yurykoretskiy/rescycler/issues/new) or share your experience with a different display or dock. Include your Mac model, macOS version, display count and what happened; omit display identifiers and personal details.

<sub>Built with SwiftUI, [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) and [displayplacer](https://github.com/jakehilborn/displayplacer). [MIT license](LICENSE) · [Third-party notices](ThirdPartyNotices)</sub>
