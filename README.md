<p align="center"><img src="docs/images/rescycler-banner.png" width="900" alt="ResCycler: macOS forgets where your external monitor is. ResCycler remembers. Set the side and orientation once from the menu bar; after every reconnect or restart it puts the monitor back, with no dragging displays in System Settings. Shown next to the real ResCycler menu."></p>

<p align="center"><sub>macOS 14+ · Apple silicon MacBook · one external display · free and open source (MIT)</sub></p>

<p align="center"><img src="docs/images/rescycler-how-it-works.gif" width="800" alt="How it works: the monitor is on the other side of the desk today, so you click right in the menu and it moves, without System Settings. You click portrait and macOS matches the upright monitor. You unplug it, macOS forgets the layout, and ResCycler restores it."></p>

## Install

```sh
brew install yurykoretskiy/tap/rescycler
rescycler
```

Homebrew builds the app on your Mac and the second command opens it in the menu bar. Turn on **Launch at login** in the menu so your layout also comes back after a restart.

## How it works

1. Click the ResCycler icon in the menu bar.
2. Pick where the monitor sits: left or right, landscape or portrait.
3. ResCycler remembers that choice. Keep **Restore arrangement automatically** on, and it puts the monitor back after every reconnect or restart.

The shortcut **⌃⌥⌘R** cycles through the MacBook resolutions you choose in **Edit preset list…**

<details>
<summary>Requirements and installation details</summary>

You need an **Apple silicon MacBook**, Homebrew, and Apple Command Line Tools with Swift 6 support. The app targets **macOS 14 or later**. For arrangement controls, keep the MacBook open and connect one external display in extended desktop mode.

The formula pins the app and keyboard-shortcut source archives by checksum and obtains displayplacer from Homebrew. The resulting app has a local ad-hoc signature. Apple has not notarized this beta. [Inspect the formula](https://github.com/yurykoretskiy/homebrew-tap/blob/main/Formula/rescycler.rb) · [Fresh Mac installation check](https://github.com/yurykoretskiy/homebrew-tap/actions/workflows/rescycler-install.yml)

On a fresh install, ResCycler reads the current arrangement and waits for your first selection before managing the external monitor. Either screen can be primary; ResCycler uses their logical desktop dimensions to place the adjoining edges together. A side-only move preserves the current rotation, including 270° portrait.

With the built-in display alone, resolution cycling is available. With mirrored screens, multiple external displays or an ambiguous setup, ResCycler suppresses arrangement changes. The menu image is rendered from the app’s SwiftUI view with example presets.

</details>

<details>
<summary>How this beta was tested</summary>

On a MacBook with a 1470-point-wide desktop and a 1600 × 900 portable monitor, all four arrangements were exercised with each display primary. The checks read back the actual desktop coordinates, rotation and primary display after each change. A side change preserved 270° and 180° rotation, and cycling the laptop resolution from 1470 to 1280 preserved the selected primary screen.

Eleven automated regression tests also cover fresh preferences, failed restore attempts, preference migration, unsupported displays and helper timeouts. Other monitors, docks and physical reconnects are useful areas for tester feedback. [Build and testing guide](docs/build-and-test.md)

</details>

<details>
<summary>Privacy, updates and uninstall</summary>

ResCycler stores preferences in your macOS user account. It reads system shortcut settings to identify conflicts and uses a bundled table of Chrome shortcuts. Display configuration happens locally. The app contains no analytics or account service. Homebrew and Swift Package Manager access the network to obtain build dependencies.

Quit the app before updating with `brew upgrade rescycler`, then run `rescycler` again. To remove the app, quit it and run `brew uninstall rescycler`.

</details>

## Feedback

[Report a problem](https://github.com/yurykoretskiy/rescycler/issues/new). Include your Mac model, macOS version, screen count, primary display, and what happened after switching sides or reconnecting. Omit display identifiers and personal details.

Built with SwiftUI, [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), and [displayplacer](https://github.com/jakehilborn/displayplacer). [MIT license](LICENSE) · [Third-party notices](ThirdPartyNotices)
