<p align="center"><img src="docs/images/rescycler-icon.png" width="80" height="80" alt="ResCycler app icon"></p>
<h1 align="center">ResCycler</h1>
<p align="center">A macOS menu bar app for MacBook users who move between desks. Restore your preferred external-monitor side and orientation, and cycle through display resolutions with a shortcut.</p>

## A desk that changes sides

<img align="right" src="docs/images/rescycler-menu.png" width="255" alt="ResCycler menu showing resolution presets and four monitor arrangements around a MacBook. Left landscape is selected.">

I built ResCycler for my own MacBook and portable monitor. Some desks have room on the left, others on the right. I also turn the monitor upright. I wanted to tell my Mac where the screen was and get back to work.

**Choose where the screen sits.** In the menu, the laptop is in the middle. The four surrounding buttons put your external monitor on the left or right, in portrait or landscape. A side-only move preserves the current rotation, including 270° portrait.

**Keep your main display.** Either screen can be primary. ResCycler uses their logical desktop dimensions to place the adjoining edges together.

**Cycle your laptop resolution.** Pick the resolutions you use and put them in order. The default shortcut is **⌃⌥⌘R** (Control–Option–Command–R). You can record a different shortcut in the menu.

<br clear="all">

## Install

You need an **Apple silicon MacBook**, Homebrew, and Apple Command Line Tools with Swift 6 support. The app targets **macOS 14 or later**. For arrangement controls, keep the MacBook open and connect one external display in extended desktop mode.

```sh
brew install yurykoretskiy/tap/rescycler
rescycler
```

The first command builds the app on your Mac. The second opens it in the menu bar. The formula pins the app and keyboard-shortcut source archives by checksum and obtains displayplacer from Homebrew. The resulting app has a local ad-hoc signature. Apple has not notarized this beta. [Inspect the formula](https://github.com/yurykoretskiy/homebrew-tap/blob/main/Formula/rescycler.rb) · [Fresh Mac installation check](https://github.com/yurykoretskiy/homebrew-tap/actions/workflows/rescycler-install.yml)

## Your first desk change

1. **Open the menu.** On a fresh install, ResCycler reads the current arrangement. It waits for your first selection before managing the external monitor.
2. **Pick the side and orientation.** Move the cursor across the shared edge. **Restore arrangement automatically** reapplies a saved choice when the layout changes. Turn it off when you want to arrange the screens yourself.
3. **Choose your resolutions.** Open **Edit preset list…**, select supported MacBook modes and drag them into your preferred order. The shortcut cycles through that list.

With the built-in display alone, resolution cycling is available. With mirrored screens, multiple external displays or an ambiguous setup, ResCycler suppresses arrangement changes. The menu image above is rendered from the app’s SwiftUI view with example presets.

## How this beta was tested

On a MacBook with a 1470-point-wide desktop and a 1600 × 900 portable monitor, all four arrangements were exercised with each display primary. The checks read back the actual desktop coordinates, rotation and primary display after each change. A side change preserved 270° and 180° rotation, and cycling the laptop resolution from 1470 to 1280 preserved the selected primary screen.

Eleven automated regression tests also cover fresh preferences, failed restore attempts, preference migration, unsupported displays and helper timeouts. Other monitors, docks and physical reconnects are useful areas for tester feedback. [Build and testing guide](docs/build-and-test.md)

## Privacy, updates and feedback

ResCycler stores preferences in your macOS user account. It reads system shortcut settings to identify conflicts and uses a bundled table of Chrome shortcuts. Display configuration happens locally. The app contains no analytics or account service. Homebrew and Swift Package Manager access the network to obtain build dependencies.

Quit the app before updating with `brew upgrade rescycler`, then run `rescycler` again. To remove the app, quit it and run `brew uninstall rescycler`.

[Report a problem](https://github.com/yurykoretskiy/rescycler/issues/new). Include your Mac model, macOS version, screen count, primary display, and what happened after switching sides or reconnecting. Omit display identifiers and personal details.

Built with SwiftUI, [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), and [displayplacer](https://github.com/jakehilborn/displayplacer). [MIT license](LICENSE) · [Third-party notices](ThirdPartyNotices)
