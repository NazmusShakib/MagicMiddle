# Magic Middle

A native macOS utility that adds middle click and pointer controls for Apple Magic Mouse.

**Current version: 2.7.7.** Built with Swift and AppKit. The current build targets Apple silicon and macOS 13 or later. That deployment target is not a claim that every macOS release or Magic Mouse model has been tested.

## Features

- Middle click by holding a selected modifier and clicking, or by physically clicking the centre of the mouse with one finger.
- Mouse speed boost with a 1–10 slider and decimal input.
- Device-dependent pointer acceleration controls.
- Modifier-assisted pointer-to-scroll conversion and focus on hover.
- Mouse battery status, optional menu bar and Dock icons, and start at login.
- Settings organised into **Middle Click**, **Pointer**, and **General**.

## Get started

1. Obtain a release archive from this repository's Releases page, if the maintainer has published one. Otherwise build from source below.
2. Quit any running copies. Move **Magic Middle.app** into **Applications**, and open that copy.
3. Grant **Accessibility** access under System Settings → Privacy & Security. Some macOS versions label this **Device Control and Data Access**.
4. For raw mouse speed boost, also enable **Input Monitoring**, then quit and reopen the app.
5. Open **Middle Click**, choose a mode, and test it. Start the speed boost at a low value in **Pointer**.

Read the [complete user guide](docs/USER_GUIDE.md) for permission repair, controls, and troubleshooting.

## Compatibility and current limitations

- The raw speed-boost reader specifically matches `Magic Mouse`, product ID `803`, and report `0x12`. Other models are not automatically supported.
- Centre click uses a private macOS multitouch API. It currently requires one contact in the middle 24% of the touch surface, and **intermittent centre-click misses have been reported**. Keyboard + click is an alternative.
- The touch monitor selects the first external multitouch device. An external trackpad or several touch devices can interfere with selection; robust device selection remains future work.
- Pointer speed code excludes identified trackpads and rejects unknown event sources. This is not a blanket guarantee that every app feature is scoped to the Magic Mouse: modifier-click conversion, for example, currently applies to incoming left-click events without device filtering.
- Acceleration controls depend on properties exposed by macOS. A successful property read-back does not prove a physical change in cursor behaviour.
- Locally built apps are ad-hoc signed, not Developer ID signed or notarized. Updating can invalidate macOS permissions. Do not disable system security protections to install this app.

## Double-click fix in 2.7.7

Added speed boost is temporarily suppressed for small movements around left clicks, and queued pre-click boost is discarded. Deliberate movement resumes boost. The user confirmed the double-click problem was resolved on their setup; broader hardware testing remains needed. The speed scale is unchanged.

## Speed scale

Version 2.7.6 spreads **v2.7.4 levels 1–5** across the full **1–10** control:

| Current level | Equivalent v2.7.4 level |
| --- | --- |
| 1 | 1 (normal) |
| 5.5 | 3 |
| 10 | 5 |

The value controls added movement; it is not an exact multiplier of total cursor speed. [Development notes](docs/DEVELOPMENT.md) explain the calculation.

## Build from source

Install full Xcode with a macOS SDK and select it as the active developer directory. There are no third-party package dependencies.

```sh
./scripts/build.sh
```

The script builds a Release app, ad-hoc signs it, and verifies the signature. Output: `build/release/Magic Middle.app`. It does not install, launch, or alter permissions. You can also open `MagicMiddle.xcodeproj` in Xcode and build the `MagicMiddle` scheme.

## Contributing and reporting issues

Read [AGENTS.md](AGENTS.md) and [development notes](docs/DEVELOPMENT.md) before changing input handling. Include app version, macOS version, mouse model, connection type, the exact status text, selected mode and boost level, and reproducible steps in a bug report. For a missed centre click, say whether it became a left click or produced no action. Remove private information from screenshots and logs.

There is no automated updater. Download and install newer releases manually.

## Privacy and permissions

The supplied source processes input locally and has no analytics, accounts, or network-upload implementation. Settings are stored in macOS user defaults. Accessibility enables event conversion and cursor/window control; Input Monitoring enables raw mouse reports. These are powerful permissions: grant them only to a build you trust.

## License and references

No license has been selected for this prepared repository. Public visibility alone does not grant reuse rights. The maintainer should choose a license and review upstream provenance before public distribution.

Existing source references: [MagicMiddle multitouch reference](https://github.com/dalofeco/MagicMiddle) and [Linux Magic Mouse report layout](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-magicmouse.c). These references do not imply a completed license audit or affiliation with Apple.
