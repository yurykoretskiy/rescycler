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
