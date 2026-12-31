# Changelog

## v2.1

- `display`: the text of the fingerprint sheet can also move on LineageOS 24, which has no "Wide" cutout. The overlay now replaces the "Double" cutout. Not tested on the phone

## v2.0

- `gestures`: new, off by default. Uses the motion sensors of Motorola: chop for the flashlight, lift to wake, flip for Do Not Disturb, lift to silence a call and tap the back for a screenshot. Each one has its own option
- Settings screen: new look, like the BakaSU manager. `Home` shows the state of the module and the device
- The conflict warning is now for NoMount Suite. NoMount by maxsteeel leaves the mounts of this module alone
- `display`: the text of the fingerprint sheet is over the icon again on kernels with SUSFS 2.4.0. This needs NoMount, or "Umount modules" off for SystemUI

## v1.9

- `refresh-rate`: new, off by default. The screen runs at 144 Hz while you touch it and at 60 Hz after 3 seconds without touch
- `streaming`: new, off by default. Protected video, as in Netflix, plays in SD. Without it, Widevine reports HD but gets no license
- Settings screen: `Settings > Check for updates` finds and installs a new version
- The repository is now `8-six/marvel_gsi_fix`. The old links still work

## v1.8.1

- `display`: the text of the fingerprint sheet has the same distance to the icon and to the lines from the app in all apps

## v1.8

- `volte`: on by default. With 4G working since v1.7, it registers on both SIMs and calls connect

## v1.7

- `network`: 4G and 5G work again after changing the "Allow 2G" switch, which left both SIMs on 3G. VoLTE needs this too. The switch itself is not changed

## v1.6.1

- Removed the pocket option of v1.6: the phone already blocks these taps by itself

## v1.6

- Tap to wake: ignores taps while the proximity sensor is covered, as in a pocket. It can be turned off

## v1.5

Two options from the stock ROM, off by default. They start and stop at once, without a reboot:

- `charge-limit`: stops charging at 80% and starts again at 75%
- `dc-dimming`: less flicker at low brightness

## v1.4

- Fingerprint: comes back by itself in about 10 seconds if its service restarts. Before, it needed a reboot
- Display: the text of the fingerprint sheet goes above the icon, so the navigation buttons do not cover it. It can be turned off

## v1.3.1

- Settings screen: quick taps on the navigation bar are no longer lost

## v1.3

Faster settings screen:

- The page no longer freezes while a command runs
- Log, device and fix pages open with their content, and update it after
- A switch needs one command instead of two
- Shorter page animations

## v1.2

Protection against a boot that ends in a black screen:

- Checks if the screen works after the boot, not only if Android says that the boot is complete
- If it does not work after about 2 minutes, turns off the fix that caused it and reboots once
- Turns off only the fix named in the crash. Without a clue, turns off fingerprint, display and camera
- A new or changed fix is turned off after one failed boot, instead of two
- The settings screen and the module list say what was turned off and why

## v1.1

- Display: fixes the black screen after a reboot, when no app could open
- Fingerprint, SMS, double tap and display: their background part never started
- Module list: the summary no longer comes before some fixes finish

## v1.0

Not published. First version as a single module. It replaces `marvel_fps_fix`, `marvel_sms_fix`, `marvel_tap_wake`, `marvel_display_fix` and `marvel_camera_fix`.

**New**

- `network`: allows 4G and 5G, once per SIM slot
- `volte`: forces VoLTE. Not tested, off by default
- Settings screen, opened from the manager
- Action button with a device report
- Settings and logs in `/data/adb/marvel_gsi_fix`, kept across updates
- Each double tap gesture can be turned off on its own

**Fixed**

- SMS: the helper restarts after a crash
- Double tap: crashes spread over a day no longer turn it off until the next reboot
- Double tap: the log has a size limit, and unlocked double taps query the system less often
- Camera: checks that the patch was applied before reporting it as active
- Display: status bar margins are no longer applied on the stock ROM
- Fingerprint and display: updating the module turns them on again after the safety switch turned them off
