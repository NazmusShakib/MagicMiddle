# Instructions for AI coding agents

## Scope and current baseline

This is Magic Middle 2.7.7, a native Swift/AppKit macOS app. Read README.md, docs/USER_GUIDE.md, and docs/DEVELOPMENT.md before editing. The user reported working speed boost and centre click after refreshing permissions, but centre click still misses intermittently. Do not describe that issue as fixed without physical testing.

## Preserve user expectations

- Keep sidebar order: Middle Click, Pointer, General. Keep the menu compact.
- Preserve bundle identifier `local.magicmiddle.desktop.v2` and existing UserDefaults keys unless an explicit migration is required. Do not rename the app or rotate identity to solve permissions.
- Keep speed level 1 neutral. Keep the 1–10 range, including numeric decimal entry.
- Current raw boost maps UI 1–10 onto v2.7.4 levels 1–5. Do not reinterpret 10 as ten times cursor speed or silently change the mapping.
- Do not change trackpad speed. Never use recent mouse activity alone to classify a shared cursor event. Require positively identified mouse input and reject unknown/trackpad sources.
- Preserve complete mouse-down/drag/up conversion. Do not change mode in the middle of an active converted click.
- Never bypass TCC, edit its database, disable SIP/Gatekeeper, or reset permissions for unrelated applications.
- Do not add telemetry, input logging, network dependencies, or global mouse preferences as a shortcut to fixing device-specific behaviour.

## Source map

- `Source/main.swift`: lifecycle, settings/sidebar, menu, event tap, middle-click conversion, login service.
- `Source/TouchMonitor.swift`: private multitouch API and centre contact test.
- `Source/PointerSettings.swift`: HID property controls, restoration, scrolling/hover, event-based MouseSpeed and raw-report RawMagicMouse.
- `Source/PointerWindow.swift`: pointer UI, ranges, numeric validation, status display.
- `Source/MouseBattery.swift`: battery lookup; multiple readings produce unavailable instead of guessing.
- `Source/MenuIcon.swift`, `Source/Assets.xcassets`: menu image and application icon.
- `MagicMiddle.xcodeproj/project.pbxproj`: build settings, version and stable identity.

## Diagnose before modifying

Distinguish permission denial, a missing event tap, missing touch contact, missing raw reports, and failed cursor movement. A visible enabled permission switch can belong to an earlier build. “Movement received” proves report arrival, not successful cursor movement. Current status text is limited and is not an end-to-end health check.

Known centre detector: exactly one contact, states 3 or 4, X 0.38–0.62, freshness under 0.3 seconds. Do not guess new private struct layouts or traverse contacts without verified layout and bounds. The first-external-device selection is a known weakness. Changing thresholds can convert intended left clicks into middle clicks; evaluate false positives as well as missed clicks.

## Build and validation

Run `./scripts/build.sh`. Keep generated artifacts in ignored `build/`. Do not commit app bundles, DerivedData, machine-specific paths, signing credentials, or personal diagnostic reports.

For changes to input logic, add meaningful focused checks for parsing, signed values, filtering, mapping boundaries and state transitions as appropriate. Compile the app after changes. Perform the manual validation checklist in docs/DEVELOPMENT.md on real hardware when available. Report build checks separately from physical checks; never infer hardware success from a successful build or synthetic input.

## Release discipline

Update MARKETING_VERSION and CURRENT_PROJECT_VERSION together for a release. Update README, user guide and CHANGELOG when behaviour changes. Keep the last known working release available. Ad-hoc signing may invalidate permissions; provide exact-app repair instructions without claiming stable trust across rebuilds. Do not replace a user's running installation or publish a GitHub release unless authorised.

This repository has no chosen license. Do not invent an author, license, Apple endorsement, notarization status, compatibility claim, or test result.

## Click stability

Preserve ClickMotionGuard and queued-motion generation checks. It protects clicks for the system double-click interval, releasing added boost after deliberate movement reaches 12 input units. Raw and event-based paths maintain separate guards. Do not suppress original OS movement or alter the speed curve to address click jitter. Run `./scripts/test-click-guard.sh` for focused checks against the actual source struct. User confirmed double-click recovery in 2.7.7; this does not establish a fix for the separately reported centre-touch misses.
