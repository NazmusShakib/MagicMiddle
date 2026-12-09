# Development and release notes

## Build

Use full Xcode with a macOS SDK. The project specifies Swift 5 mode, macOS 13 deployment, and arm64 architecture. It uses Cocoa/AppKit, ApplicationServices, IOKit, CoreServices, ServiceManagement, and dynamically loaded private APIs. No package-manager dependencies are required.

Run `./scripts/build.sh`, or build the MagicMiddle scheme in Xcode. The script's build output is ignored by Git. Ad-hoc signing is intended for local builds and does not replace Developer ID signing/notarization for public distribution.

## Input paths

The session CGEvent tap converts left down/drag/up into matching middle events, preserving the conversion decision for the gesture. It also handles identified-mouse pointer-to-scroll events and the older event-based speed path. RawMagicMouse separately opens a nonexclusive IOHID report interface for Magic Mouse product ID 803 and reads report 0x12. Signed X/Y deltas are decoded from bytes 2–5; malformed lengths and implausibly large deltas are rejected.

Raw movement requires Accessibility and Input Monitoring. The reader queues added displacement on the main thread and constrains it to screen bounds. Do not count a received packet as evidence that the warp succeeded. Do not blindly apply both raw and event-based scaling; inspect the existing duplicate-path suppression before changing either.

TouchMonitor uses MultitouchSupport private symbols and fixed offsets for the first contact only. It selects the first non-built-in touch device. This is not robust identification of a Magic Mouse and is a known limitation, particularly with external trackpads.

## Speed mapping

In 2.7.6, for UI value s in [1,10]:

```text
v2.7.4 equivalent = 1 + (s - 1) × 4/9
added-motion factor = (equivalent - 1) × 4
```

Thus 1 → factor 0, 5.5 → factor 8, 10 → factor 16. Version 2.7.4 used factor `(s - 1) × 4`; v2.7.5 used `(s - 1) × 2`. Current mapping was explicitly requested to spread v2.7.4 levels 1–5 over the full bar. It is not a guarantee of total cursor-distance multiplication. The generic event-based path uses its own multiplier and was not remapped.

## Persistence and restoration

Preferences use UserDefaults under `local.magicmiddle.desktop.v2`. Important keys include `centreMode`, `modifier`, `mouseSoftwareMultiplier`, `settingsSectionName`, `showMenu`, `showBattery`, `showDock`, and the `pointer…` keys in PointerSettings. HID baseline data and applied-control records support restoration. Preserve those records; do not delete them before attempting restoration. Login registration is handled by SMAppService, not a handmade LaunchAgent.

## Manual validation checklist

Record hardware, OS, build identity, and pass/fail for each relevant item. Run `./scripts/test-click-guard.sh` for focused click-motion checks; it extracts the current struct from source before compiling the tests. These do not replace physical hardware checks.

- Fresh install and replacement install from Applications; verify the running build's permissions.
- Keyboard middle click for all presets; down, up, and drag; changing modes during a held gesture.
- Centre click with one centred finger, off-centre finger, two fingers, and quick repeated presses. Track misses and accidental middle clicks separately.
- Boost at 1, 5.5, and 10; numeric decimals and invalid values; persistent value after restart.
- Trackpad movement alone, mouse movement alone, and alternating devices: trackpad must not acquire speed boost.
- Multiple displays and screen edges; no runaway warp or recursive movement.
- Disconnect/reconnect, sleep/wake, permission revocation and recovery. Treat reconnection failures as issues, not supported behaviour.
- Acceleration property read-back AND physical effect; restoration success/failure.
- Pointer-to-scroll, hover focus, other mouse utilities, and external touch devices.
- Battery unavailable/available, both icons hidden then reopen, start-at-login enable/disable, quit.

## Publishing checklist

1. Review source provenance and select a license before distributing for reuse. No license is supplied yet.
2. Resolve or clearly disclose centre-click intermittency and hardware limitations.
3. Verify version/build numbers and the unchanged bundle ID; build, sign, and inspect the icon.
4. Test physical input and permission recovery, recording limitations rather than asserting universal compatibility.
5. Decide on Developer ID signing/notarization. Keep credentials outside the repository.
6. Publish source and attach a versioned app archive to a release. Do not commit build products.
7. Include user guide, release notes and permission-refresh steps. Tag only the tested commit.

## Useful issue details

Version, macOS version, exact mouse model, connection, status text, modifiers and mode, boost value, other input utilities, and whether failed centre clicks become left clicks. Prefer minimal diagnostics; avoid raw input logs or device identifiers unless necessary and knowingly shared.

## 2.7.7 click-motion protection

ClickMotionGuard is notified before click conversion on left down/up. It suppresses only added movement during the system double-click interval until net movement reaches 12 input units, then permits deliberate movement. Raw queued work records a generation; clicks invalidate old work. The generic mouse path resets its prior position when suppressed. Checks cover jitter, repeated clicks, expiry, deliberate movement and generation changes. Release build and signature passed; the user subsequently confirmed double-clicks working. Broad hardware and drag regression coverage is still needed.
