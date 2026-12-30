# Changelog

## v1.1

- Display: fixes the black screen after a reboot, when no app could open
- Fingerprint, SMS, double tap and display: their background part never started
- Module list: the summary no longer comes before some fixes finish
- Display: off by default until the fix is tested on the phone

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
