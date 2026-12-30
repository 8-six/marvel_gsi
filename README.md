# marvel_gsi_fix

KernelSU module that fixes fingerprint, SMS, double tap, display, camera and mobile network when running a GSI on the Motorola Edge 70 Fusion (`marvel`).

| Device | Firmware | GSI | Root |
|:---:|:---:|:---:|:---:|
| XT2605-3 | A171SWEH.36-31-2 | RestlessOS 17.0.0, installed or through DSU | BakaSU |

The original fixes were tested on a single phone, with this combination. The module is in daily use on this phone. The [compatibility table](#compatibility) shows what was not tested.

See [docs/SCOPE.md](docs/SCOPE.md) for what comes next.

## Fixes

| Fix | Without it | With it |
|:---|:---|:---|
| `fingerprint` | Enrollment fails | Fingerprint unlock works |
| `sms` | SMS does not arrive | SMS arrives, even with the screen off |
| `tap-wake` | Double tap does nothing | Wakes the screen, and turns it off on the lock screen |
| `display` | No camera cutout, 24 dp status bar | Cutout, status bar and corners with the stock sizes. |
| `camera` | No ultra-wide, 352×288 video | Ultra-wide, 4K on the main camera and 1080p on the others |
| `network` | 4G and 5G may be blocked, also by turning 2G off | Allows both, and keeps 2G as you left it |
| `volte` | VoLTE is not offered | Calls over 4G. Needs the [IMS service](docs/INSTALL.md#5-configure) |
| `charge-limit` | Charges to 100% | Stops at 80% and starts again at 75%. Off by default |
| `dc-dimming` | Not available | Less flicker at low brightness. Off by default |
| `refresh-rate` | One rate all the time | 144 Hz while you touch the screen, 60 Hz after 3 s without touch. Off by default |
| `streaming` | Protected video does not start | It plays in SD. Off by default |
| `gestures` | The Motorola gestures do nothing | Flashlight, wake, Do Not Disturb, silence and screenshot. Off by default |

`charge-limit`, `dc-dimming`, `refresh-rate`, `streaming` and `gestures` start and stop at once. The others need a reboot.

To unlock with your fingerprint while the screen is off, keep both `fingerprint` and `tap-wake` on.

## Install

To go from the stock ROM to RestlessOS, follow the [install guide](docs/INSTALL.md). If the GSI is already on the phone:

1. Download the zip from [Releases](https://github.com/8-six/marvel_gsi_fix/releases).
2. Install it in the KernelSU manager. It removes the five old modules, and keeps off what you had turned off.
3. Reboot twice. Some fixes only apply on the second boot.

The module opens a settings screen in the manager, with the status, options and log of each fix. The Action button prints a report.

To update, tap `Settings > Check for updates` in this screen, and then reboot.

## If a boot fails

The module checks if the screen works after each boot. If it stays black for about 2 minutes, the module turns off the fix that caused it and reboots once. It never changes other modules, and only `fingerprint`, `display` and `camera` can be turned off this way.

- The settings screen shows what was turned off and why. Turn the fix on again there, or update the module.
- The crash is saved in `logs/guard-crash.txt`, and is part of the report.
- If the phone stops before Android starts, hold power and volume down to restart it. The fix is turned off after two of these boots, or after one if it is new.
- As a last resort, press volume down repeatedly right after the logo. BakaSU then disables all modules.

## Configure

Use the settings screen, or a root shell. Settings are files in `/data/adb/marvel_gsi_fix/config`, with `1` for on and `0` for off. They are kept when you update, and apply after a reboot, except the five that start and stop at once.

```bash
su -c 'echo 0 > /data/adb/marvel_gsi_fix/config/tap-wake.enabled'
```

| File | Default | Effect |
|:---|:---:|:---|
| `<fix>.enabled` | `1`, except `charge-limit`, `dc-dimming`, `refresh-rate`, `streaming` and `gestures` | Turns the fix on or off |
| `tap-wake.finger_wake` | `1` | Touching the fingerprint area wakes the screen |
| `tap-wake.double_tap_sleep` | `1` | Double tap on the lock screen turns the screen off |
| `fingerprint.keep_mounts` | `0` | Faster recovery if the fingerprint service restarts, but apps can see the mounts |
| `display.fingerprint_text` | `1` | Shows the fingerprint text above the icon, so the navigation buttons do not cover it |
| `gestures.<gesture>` | `1`, except `back-tap` | Uses `chop`, `lift`, `flip`, `silence` or `back-tap` |
| `sms.force` | `0` | Runs even if the ROM already has the fix |

Logs are in `/data/adb/marvel_gsi_fix/logs`. Files ending in `.old` are from the previous boot.

## Compatibility

`[x]` works  `[~]` works with limits  `[ ]` does not work  `[?]` not tested

| | Function | Notes |
|:---:|:---|:---|
| `[x]` | Fingerprint | With `fingerprint` |
| `[x]` | SMS | With `sms` |
| `[~]` | Calls | VoLTE with `volte`. Outgoing calls connect; audio and incoming calls on 4G have not been tested |
| `[~]` | 4G and 5G NSA | With `network` |
| `[x]` | Wi-Fi and hotspot | 2.4 and 5 GHz |
| `[x]` | Bluetooth | Tested in a call |
| `[x]` | GPS | |
| `[x]` | Audio and microphone | |
| `[x]` | Proximity sensor | |
| `[x]` | Fast charging | |
| `[~]` | Camera | With `camera`. The app must let you choose the lens, like Open Camera. See below |
| `[~]` | eSIM | Activate it on the stock ROM first: the modem refuses the commands from OpenEUICC |
| `[~]` | Play Integrity | Only `MEETS_BASIC_INTEGRITY` |
| `[ ]` | RCS | The messaging app of the ROM does not offer it |
| `[?]` | NFC payments | Reading tags works, and the controller starts. Not tested at a terminal |
| `[~]` | Protected streaming | Only SD, with `streaming`. The secure chip refuses to make the certificate for HD |

### Ultra-wide in Open Camera

The three cameras are ID 0 (main), 1 (front) and 2 (ultra-wide). By default, the switch button in Open Camera only goes between main and front. Turn on `Settings > Camera API > Camera2 API` to make it go through all three.

## Limits

| Fix | Limit |
|:---|:---|
| All | Only work on GSIs based on TrebleDroid. They stay inactive on the stock ROM |
| `fingerprint` | Needs the driver of this firmware. If the fingerprint service restarts, it returns in about 10 s, up to 5 times in a row |
| `sms` | Stays idle if the ROM already has the fix |
| `tap-wake` | With the proximity sensor covered, as in a pocket, the phone ignores the gestures by itself. Turns the screen off only on the lock screen, in an area without notifications and above the fingerprint icon |
| `display` | Fixed sizes, for the 1272×2772 panel. |
| `camera` | Needs the driver of this firmware |
| `refresh-rate` | Replaces the refresh rate of Android and of the TrebleDroid app while it is on. Movement without a touch, as in a video, runs at 60 Hz |
| `streaming` | Only SD. Apps can find the mount that it uses |

`fingerprint`, `display` and `camera` turn themselves off after two boots that do not finish. Updating the module turns them on again.

## Build

```bash
make NDK=/path/to/android-ndk-r27c
make test NDK=/path/to/android-ndk-r27c
make test-webui NDK=/path/to/android-ndk-r27c   # also saves screenshots, needs Playwright
```

The zip goes to `dist/`. Run `make help` for the other targets.

| Folder | Contents |
|:---|:---|
| `src/module` | What goes into the zip: scripts at the top, one folder per fix in `features/`, settings screen in `webroot/` |
| `src/native` | C and C++ sources |
| `src/display` | Sources of the display overlay and of `bar.jar` |
| `src/network` | Source of `networks.jar` |
| `tools` | Scripts to install the GSI from a PC |
| `tests` | Tests that run on a PC. Mounts, SELinux and hardware can only be tested on the phone |

Do not change the `id` in `module.prop`: KernelSU would install a second module instead of updating this one.

To publish, raise `version` and `versionCode`, update `CHANGELOG.md` and push a tag with the date, like `2026.12.31`.
