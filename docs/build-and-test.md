# Building and testing ResCycler

## Build a local copy

Use a Swift 6-compatible Apple toolchain and Homebrew on an Apple silicon Mac. From Terminal, run:

```sh
brew install displayplacer
git clone https://github.com/yurykoretskiy/rescycler.git
cd rescycler
./scripts/build-app
```

The script uses the pinned KeyboardShortcuts version in `Package.resolved`, prepares the helper from the Homebrew installation, compiles the Swift app and copies both resource bundles into the app. It signs the local build ad hoc and prints the app path. To launch this copy after building:

```sh
open .build/ResCycler.app
```

Quit any other running copy first. Builds share the macOS preference domain. Use a separate macOS user for a genuine first-install check without disturbing existing preferences.

## Regression tests

With Xcode selected and the helper prepared by the build script, run:

```sh
swift test
```

The tests exercise display geometry and preference handling through simulated display services. The process-runner tests use harmless local commands to fill output pipes, fail, time out and cancel. These tests do not rearrange the desk.

## Check a real desk

Record the original monitor positions, angles, resolution and primary display before starting. Keep System Settings → Displays accessible.

| Try this | Check this |
| --- | --- |
| Launch with fresh preferences and a monitor already on the left | The desktop stays where you put it. |
| Choose left/right in landscape and portrait | Move the pointer across the adjoining edge in both directions. |
| Start at 270° portrait, then change sides | The image stays upright and the rotation remains 270°. |
| Set the external screen as primary, then cycle the laptop resolution | The external remains primary and the screens still meet. |
| Disconnect and reconnect after saving an arrangement | The saved position returns when automatic restoration is enabled. |
| Turn restoration off, then move a screen in System Settings | Your manual layout persists. |

Restore the original display configuration when finished. Include hardware, OS version, expected result and observed result in an issue. A fixture test cannot establish how a particular monitor handles rotation.

## Publish a beta

<!-- #claude -->
Users install from `Formula/rescycler.rb` in [yurykoretskiy/homebrew-tap](https://github.com/yurykoretskiy/homebrew-tap). The formula builds from the tagged source archive, so `brew upgrade rescycler` sees a new beta only after the formula changes.

1. In this repository, raise `CFBundleVersion` in `Assets/Info.plist` by one (beta.2 is `13002`). Keep `CFBundleShortVersionString` at the release number. Run `./scripts/build-app` and `swift test`, then commit.
2. Tag the commit and push both:

   ```sh
   git tag -a v1.3.0-beta.3 -m "ResCycler v1.3.0-beta.3"
   git push --atomic origin main refs/tags/v1.3.0-beta.3
   ```

3. Hash the archive Homebrew will download:

   ```sh
   curl -fsSL https://github.com/yurykoretskiy/rescycler/archive/refs/tags/v1.3.0-beta.3.tar.gz | shasum -a 256
   ```

4. In the tap, change only the top-level `url`, `version` and `sha256` in `Formula/rescycler.rb`. Leave the `keyboard-shortcuts` resource checksum alone unless `Package.resolved` changed. Push the tap's `main`.
5. Check that the tap's [Fresh Mac install](https://github.com/yurykoretskiy/homebrew-tap/actions/workflows/rescycler-install.yml) workflow passes, then run `brew update && brew upgrade rescycler` on a Mac with the previous beta.

A GitHub release page is optional. Homebrew uses only the tag archive and the formula.
