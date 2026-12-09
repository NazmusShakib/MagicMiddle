# Magic Middle user guide

This guide describes version 2.7.7. Some features depend on your mouse model and macOS version; see the compatibility notes in the README.

## 1. Install and allow access

Connect your Magic Mouse first. Extract the release archive, quit any previous copy, and move Magic Middle.app to Applications. Open it from Applications rather than running several downloaded copies.

The current release build is for Apple silicon. It is locally ad-hoc signed, not notarized. If macOS blocks it, confirm where it came from; use only the normal macOS approval flow if you trust the build. Do not disable system protections.

### Accessibility

In Magic Middle, select Middle Click → Open Accessibility Settings. In System Settings → Privacy & Security → Accessibility (called Device Control and Data Access on some systems), add the app from Applications and turn it on. This enables click conversion and cursor/window control.

### Input Monitoring

In Pointer settings, use Input Monitoring… to open the relevant privacy page. Enable Magic Middle and fully quit and reopen it. Raw Magic Mouse speed boost needs this permission in addition to Accessibility.

### After an update

A new ad-hoc signed build may lose permission even when the switch looks enabled:

1. Quit Magic Middle, including any other running copies.
2. Remove only Magic Middle from Accessibility using −.
3. Use + to add Applications → Magic Middle.app, and enable it.
4. Confirm Input Monitoring is enabled for the installed app as well. If it remains denied, refresh only that app's entry there too.
5. Reopen from Applications and inspect the Middle Click status. Use Retry Access if needed.

You may be asked to authenticate by macOS. Never share your password in an issue report.

## 2. Middle Click

Select a Click mode. Changes save automatically.

### Keyboard + click

Hold the selected modifier and physically left-click. Available choices are Option, Control, Shift, Command, Control + Option, Shift + Option, and Control + Shift. These are preset modifiers, not arbitrary keyboard shortcuts. This conversion is not currently restricted to a particular mouse.

### Centre click — no keyboard

Lift your other fingers, place one finger on the central strip, and physically press the mouse. A light touch alone is not a click. Test on a browser link that normally supports middle-click opening in a new tab.

The current detector accepts only a single touch within the central 24% of the surface. Another resting finger or a slightly off-centre press can cause an ordinary left click. Intermittent misses are a known issue. If you need consistent behaviour, try Keyboard + click while reporting the centre-click problem.

Middle-click behaviour depends on the application. Not every app assigns an action to it.

## 3. Pointer

### Mouse speed boost

Use the slider or type a decimal value from 1 to 10 in the number field and press Return. Slider changes apply when you release it.

- 1 adds no speed boost.
- Higher levels add more movement from recognised mouse input.
- Start low and increase gradually.
- In this release, 10 equals v2.7.4 level 5; 5.5 equals v2.7.4 level 3.

These values are relative boost levels, not exact multiples of cursor distance. Speed also depends on system acceleration and your physical movement. The raw reader supports a specific Magic Mouse interface; receiving reports does not establish support for every Magic Mouse generation.

Speed code excludes trackpads. Other positively identified mice may use a separate event-based speed path with different behaviour.

### Pointer acceleration and disabling it

Acceleration means a fast hand movement moves the cursor farther than a slow movement over the same physical distance. It helps combine precise small movements with fast travel across the screen.

The acceleration slider runs from 0 to 40. The disable option and slider depend on device support and may be unavailable. Even if a HID value reads back successfully, the driver may not visibly change cursor behaviour. Use the speed boost control for the app's added movement.

### Revert to previous system settings

This attempts to restore supported pointer values captured before your adjustments; these are not necessarily factory defaults. It also resets boost to 1, turns pointer-to-scroll conversion off, and disables focus on hover. The shortcut is Control + Option + Command + 7. Restoration may fail if the device is unavailable.

### Convert pointer movement to scrolling

Choose Off or a modifier: Option, Control, Shift, or Command. Hold that modifier and move an identified mouse to scroll horizontally or vertically; release it to move normally. Trackpad and unidentified input are excluded from this path. A modifier used for both scrolling and middle click may be inconvenient; choose distinct modifiers if necessary.

### Focus windows on hover

After a short hover, the app requests focus without intentionally raising the window. Hold Control to pause. Some applications do not support this focus behaviour. This acts on the window beneath the shared cursor and is not a separate per-device preference.

## 4. General and the menu bar

| Setting | Purpose |
| --- | --- |
| Show mouse icon in menu bar | Shows or hides the menu bar entry. |
| Show battery percentage beside menu bar icon | Adds charge text beside the icon when available. |
| Show in Dock | Shows or hides the Dock entry. |
| Start at login | Registers the installed app to start for your account. macOS may require approval in General → Login Items. |

If both icons are hidden, open Magic Middle from Applications to return to settings. Closing the settings window does not quit the utility. Use Quit Magic Middle to stop it.

The menu includes battery/status, Enabled, Settings, and Quit. Enabled pauses/resumes event conversion and raw speed boost; it is not a command to restore every previously written system pointer property. Use Revert for restoration.

Battery information refreshes about every 30 seconds. It can be unavailable when the mouse is disconnected, the property is missing, or more than one matching battery reading exists.

## Double-click stability

Version 2.7.7 avoids amplifying small movements around clicks. Deliberate movement restores boost, while normal system motion continues throughout. If folders still fail to open, compare Keyboard + click with boost 1, then your preferred boost, and report the difference. The user confirmed double-click recovery on their setup.

## 5. Troubleshooting

| Symptom | What to check |
| --- | --- |
| Waiting for permission, or “not granted access to this build” | Follow the exact-app permission refresh above. |
| Access granted but monitoring failed | Try Retry Access, then fully quit and reopen. |
| Centre click works only sometimes | One finger only, physical centre press, correct mode. Report whether it becomes a left click or does nothing. |
| No external touch device | Reconnect the mouse and restart. Other external touch devices may cause incorrect selection. |
| Speed slider moves but cursor does not change | Confirm both permissions, Enabled, boost above 1, and supported mouse. Note the exact Pointer status. |
| “Movement received” | Reports are arriving; this alone does not confirm successful boost. |
| Input Monitoring denied | Enable it for the installed build, then quit and reopen. |
| Mouse interface cannot open | Save the displayed error code; another mouse utility may be using it. Temporarily quit other mouse utilities for comparison. |
| Unexpected click or speed behaviour | Run only one Magic Middle copy; compare with other remapping tools quit. |
| Battery unavailable | Reconnect, wait 30 seconds, and check whether multiple mice are connected. |

For support, include version, macOS version, mouse model, selected settings, exact status/error, and steps to reproduce. Do not include passwords, serial numbers, Bluetooth addresses, or unrelated private screenshots.

## 6. Update or uninstall

To update, quit the app, replace it in Applications, reopen, and verify permissions. Preferences normally persist. No automatic updater is included.

To uninstall, first use Revert to previous system settings if you want the saved pointer baseline restored. Turn Start at login off, quit, move the app to Trash, and remove its privacy entries if desired. User preferences may remain on disk; deleting the app alone does not guarantee that all settings or previously applied driver values are erased.
