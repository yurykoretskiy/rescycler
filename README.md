# ResCycler

A macOS menu bar app for MacBook users who move between desks. Restore your preferred external-monitor side and orientation, and cycle through display resolutions with a shortcut.

The beta is for MacBook owners who move a single external or portable monitor between desks and want quick control over its side, orientation, and their usual resolutions. Keep the built-in display active. This release targets Apple silicon and macOS 14 or later with a Swift 6-compatible Apple toolchain.

## Install with Homebrew

With Homebrew and Apple’s Command Line Tools installed, run these commands in Terminal.

```sh
brew install yurykoretskiy/tap/rescycler
rescycler
```

The first command builds the Swift app on your Mac. Homebrew retrieves a pinned KeyboardShortcuts source archive and its standard displayplacer package. The second command opens the app from Homebrew’s installation directory. Installation and launch are separate so you can inspect the formula before running the app. The bundle uses a local ad-hoc signature and has no Apple notarization. [Read the formula](https://github.com/yurykoretskiy/homebrew-tap/blob/main/Formula/rescycler.rb).

## Use

1. Open the menu bar control with your MacBook and one external screen connected. On a fresh setup, the current arrangement is shown before you choose one.
2. Choose the external monitor’s side and orientation. Use the automatic restore control when you want ResCycler to reapply a saved layout.
3. Open the resolution preset editor, select supported MacBook resolutions, and drag them into your preferred order. Press Control–Option–Command–R to cycle, or record a different shortcut.

To update, run `brew upgrade rescycler` and reopen the app. To remove it, quit from its menu, then run `brew uninstall rescycler`. Preferences are stored in your macOS user account.

## Privacy and feedback

Display detection and configuration happen on your Mac. ResCycler reads system keyboard-shortcut preferences to warn about conflicts. The app contains no analytics or account service. Homebrew and Swift Package Manager access the network to obtain build dependencies.

When filing an issue, mention your Mac model, macOS version, display count, which display was primary, and what happened when you changed sides or rotated the monitor. Screenshots are optional. Please omit display identifiers and personal information.

## Build from source

Install displayplacer with `brew install displayplacer`, clone this repository and run `./scripts/build-app`. The script prints the app path when assembly finishes. It leaves launching to you. Development tests use `swift test` with Xcode selected after preparing the helper via the build script.

ResCycler and its dependencies include [license notices](ThirdPartyNotices). ResCycler uses [displayplacer](https://github.com/jakehilborn/displayplacer) for display configuration and [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) for global keyboard shortcuts.
