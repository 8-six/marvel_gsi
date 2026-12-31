# Module scope

Plan of the module that joins the five old ones. **v1.9 is on `develop`.** v1.0 failed on the phone and must not be published. Updated on 2026-12-30.

| Field | Value |
|:---|:---|
| Name | Marvel GSI Fix |
| `id` | `marvel_gsi_fix` (do not change it once published) |
| Zip | `marvel-gsi-fix-<version>.zip` |
| Device | Only the `marvel` (XT2605-3), firmware A171SWEH.36-31-2 |
| Tested ROM | RestlessOS 17.0.0-202611021750, based on TrebleDroid and GrapheneOS |

**Confidence:** `high` = already works in the old modules, or is just a script; `medium` = the mechanism is confirmed in code or documentation, but not on the phone; `low` = it is not known if the device offers it.

## Versions

| Version | Goal | Condition to publish |
|:---|:---|:---|
| v1.0 | Join everything without losing what already works | Not published: black screen, see v1.1 |
| v1.1 | Fix the black screen caused by the display fix | Boot and the five original fixes tested on the phone |
| v1.2 | Protection against a black screen | A normal boot on the phone does not trigger it |
| v1.3 | Faster settings screen | Checked on the phone |
| v1.4 | Fingerprint recovery and the text of the fingerprint sheet | Checked on the phone |
| v1.5 | Charge limit and DC dimming | Checked on the phone, the limit with a real charger |
| v1.6 | No taps in the pocket | Checked on the phone, with the sensor covered |
| v1.7 | 4G, 5G and VoLTE with 2G turned off | Checked on the phone |
| v1.8 | Defaults for this phone: VoLTE on | Checked on the phone |
| v1.9 | High refresh rate only on touch, protected video in SD, and updates in the settings screen | Checked on the phone |
| Later | Touch settings and Moto gestures | Someone asks for them |

### v1.0

| Item | How | Confidence |
|:---|:---|:---:|
| Fingerprint, SMS, double tap, display and camera | One folder per fix, in separate processes: one failure does not stop the others | high |
| Different firmware or sensor | Only the affected fix stays inactive. The installation continues | high |
| Turning a fix off | `config/<fix>.enabled` in `/data/adb/marvel_gsi_fix`, kept across updates | high |
| Safety switch after two unfinished boots | Per fix, for fingerprint and display | high |
| Migration | The installer marks the five old modules for removal | medium |
| Uninstall | `uninstall.sh` undoes the persistent properties that the module saved | medium |
| 4G and 5G on both SIMs | `cmd phone set-allowed-network-types-for-users`, once per SIM. Skips an empty slot, which returns an error | high |
| VoLTE available | `persist.dbg.volte_avail_ovr`, which TrebleDroid also uses. `cmd phone cc` was refused even with root. Off by default | low |
| Auxiliary cameras | `persist.sys.phh.include_all_cameras=true`, the same switch as TrebleDroid. Already on in the test phone | high |
| SMS: restart the helper if it crashes | Loop with a limit | high |
| Double tap: reset the crash count | It used to give up after 10 crashes in the same boot, even spread out | high |
| Double tap: fewer queries | While unlocked, one `dumpsys` every 3 s at most | medium |
| Log size limit | The double tap log grew on every gesture | high |
| Status in the module list | KernelSU's `override.description`, like "5 of 5 fixes active". Not checked on BakaSU | medium |
| Update notice | `updateJson`, from the latest release. Only works once a release is published | medium |
| Report | `action.sh`, see below | high |
| Settings screen | `webroot/`, opened by the manager. Status, options, logs and report | medium |
| Conflict warning | The report and the installer point out the cases in "Other modules" | high |

**The report shows:** the status of each fix; firmware and ROM; RKP; IMS; `secure app spawning`, which breaks root; `/metadata` on `tmpfs`; memory, temperature and battery. It never shows IMEI, phone number, account or serial number.

### v1.1

On the first boots of v1.0, the system started but no app could open, not even SystemUI. The crash reports of 2026-12-29 show the zygote children failing to open the idmap of the display overlay, which was already deleted.

- The overlay covers the file of the ROM's "Tall" cutout, but had another package name. The zygote creates the idmap for that path early in the boot.
- According to AOSP, the overlay manager then sees that the "Tall" package is gone and deletes the idmap by its path, which is now the one of our overlay. It does not create it again for this kind of overlay.
- It is not known why the old `marvel_display_fix`, with the same mount, did not fail.

| Item | How | Confidence |
|:---|:---|:---:|
| Keep the idmap | The overlay has the same package name as the file it covers, so no package disappears. Checked on the phone on 2026-12-30, in the same change of file that failed before | high |
| Coming from the old name | The first boot goes without the mount, so Android forgets the old package. Not tested on the phone | medium |
| Start the background part of each fix | `has_legacy_module` overwrote the `dir` variable of `service.sh`. Checked on the phone: fingerprint, SMS and double tap start | high |

### v1.2

The two-boot safety switch would not have caught the black screen of v1.0: Android set `sys.boot_completed` anyway, as the log of the network fix shows.

| Item | How | Confidence |
|:---|:---|:---:|
| Check the screen | `guard.sh`: about 20 s with the same SystemUI process and a window with focus. The lock screen counts | high |
| Recover without help | 2 min after the boot is complete, or 10 min without completing it: turns off the fix and reboots, only once | medium |
| Find the culprit | Looks for the files of each fix in the crash log. Without a clue, turns off the three fixes that touch system files | medium |
| Trial after an update | A fix with a new hash is turned off after one boot that ended with the buttons (`ro.boot.bootreason`) | medium |
| Notice | The reason stays in the settings screen and in the module list | high |

Another module that breaks SystemUI can make this one turn off its fixes by mistake. They can be turned on again in the settings screen.

### v1.3

| Item | How | Confidence |
|:---|:---|:---:|
| No frozen page | `ksu.spawn` instead of `ksu.exec`, which stops the page until the command ends | high |
| Pages open with content | The logs and the device are read when the app opens. Each page shows the last answer and then the new one | high |
| No lost taps | The screen changes at once and only the new content is animated. Reading again waits for a pause in the taps | high |
| Faster switches | `cli.sh set` answers with the new status, so a change needs one command instead of two | high |

### v1.4

| Item | How | Confidence |
|:---|:---|:---:|
| Fingerprint returns if the service restarts | `resetprop -w` waits for the process to change, then the mounts are done again and removed. Checked on the phone: about 10 s after the service was killed | high |
| Text of the fingerprint sheet | An overlay for the style that only this text uses, mounted over the unused "Double" cutout ("Wide" before v2.1). No app and no Vector. Checked on the phone with "Wide" | high |

### v1.5

Off by default. They start and stop at once, without a reboot.

| Item | How | Confidence |
|:---|:---|:---:|
| Charge limit | `upper_limit` and `lower_limit` of the `qpnp_adaptive_charge` kernel module, as 80 and 75. `-1` is off, also after every boot. The status changed to "Not charging" in a test, but with a weak USB port: to be checked with a real charger | medium |
| DC dimming | `setDcMode` in the Motorola service `IDisplayPanel`. The driver turns it off every time the screen turns on, so the module waits for `debug.tracing.screen_state` and turns it on again | high |

The ROM already has these, so the module does not repeat them:

| Item | Where |
|:---|:---|
| Fixed refresh rate | TrebleDroid settings, forced FPS. It wins over `peak_refresh_rate` and `min_refresh_rate`, which are ignored while it is on |
| Colors | Android display settings |

### v1.6

| Item | How | Confidence |
|:---|:---|:---:|
| Ignore taps in the pocket | Not needed. With the proximity sensor covered, the phone sends no gesture to `tapwake`, checked with the check of the module turned off. The gesture is dropped before Android receives it. `mmi_stow` in the kernel probably does this, with the Motorola sensor and touch services. All of them are in `vendor` or `vendor_dlkm`, which a GSI does not replace, so other GSIs should behave the same. Only tested on RestlessOS. The module had its own check in v1.6, removed in v1.6.1 | high |

### v1.7

Found on 2026-12-30: both SIMs were on 3G, even with 4G and 5G allowed.

| Item | How | Confidence |
|:---|:---|:---:|
| Filter of the "Allow 2G" switch | Android keeps one filter of network types per reason, and only uses what all of them allow. This one starts from the default network of the ROM, 3G, so changing the switch leaves only 3G. `AllowNetworks` adds the types that are not 2G through `ITelephony`, because `cmd phone` only changes the filter of the user. Both SIMs went to 4G in about 10 s | high |
| VoLTE | IMS registered on both SIMs right after that, with voice available and `volte` on, also after a reboot. A call between the SIMs connected in about 20 s and stayed on 4G. The other SIM did not ring, as only one of them can be in use at a time. Not tested: audio and incoming calls | medium |
| SMS on 4G | Between the two SIMs, with the screen off: arrives in about 15 to 20 s, against 10 s on 3G. Sending over IMS is refused, so Android sends again over the normal path | high |
| Camera files | 12 MP photo and 4K video on the main camera, 8 MP photo and 1080p video on the front one, in the camera app of the ROM | high |

### v1.9

| Item | How | Confidence |
|:---|:---|:---:|
| 144 Hz on touch | `touchrate` reads only `BTN_TOUCH` from the touch panel. It changes the mode with code 1035 of SurfaceFlinger, the code of the forced FPS in the TrebleDroid app. The panel was at 144 Hz in the first reading, less than 0.1 s after the touch. The owner tested it with the finger and saw no problem | high |
| Not the Android limits | With 60 to 144 Hz permitted, SurfaceFlinger used 60 or 90 Hz, also during a scroll | high |
| Release | After code 1035 releases the mode, the panel keeps the last rate until Android changes its limits. Thus `off.sh` forces 144 Hz first, and then sets the value of the TrebleDroid app again | high |
| Protected video in SD | `streaming`, see "Protected streaming". Not tested with a real streaming app | medium |
| Update | `cli.sh update` gets the latest release from GitHub over HTTPS. It checks the `id` and the `versionCode` in the zip, and gives it to `ksud module install` | medium |

Power on 2026-12-30, on the home screen without touch, at brightness 40 and without a cable, two times each:

| Mode | Power |
|:---|:---:|
| Forced 144 Hz | 1.03 and 1.06 W |
| Released, 60 Hz | 0.59 and 0.53 W |

The power with `refresh-rate` on was not measured. When idle, it uses the same 60 Hz.

### Later

Read on the phone on 2026-12-30, without changing anything.

| Item | How | Confidence |
|:---|:---|:---:|
| Touch sensitivity | `sample`, `interpolation` and `edge`, all `0` now. The values are not known | low |
| Moto gestures | The sensors exist: chop, flip to mute, lift to view and back tap. They need a program that listens all the time | low |

## RKP

**Decision: leave it out for now.** Restoring the server address is not enough, because the secure chip refuses the request. The report only shows the state.

RKP gets from Google the certificates that prove that a key is in the secure chip. On a GSI:

- The server address is in the `remote_provisioning.hostname` property, set by the manufacturer in the system.
- AOSP notes that a GSI replaces the `remote_provisioning.*` properties, so Motorola's value is lost.
- If it is empty, Android treats RKP as off.
- TrebleDroid does not set it in the files that were checked. GrapheneOS, the origin of RestlessOS, has its own server. What reaches RestlessOS is not known.

**Fix tested, without success:** restoring the two stock values with `resetprop -n` in `post-fs-data`. Do not use the GrapheneOS server, which is kept for their devices.

| Could improve | Does not change |
|:---|:---|
| Apps that use a hardware key without requiring a locked bootloader | Play Integrity `DEVICE` and `STRONG`: they require a locked bootloader |
| Keeping `BASIC`, which requires a Google attestation root on Android 13+ | The "unlocked" state recorded in the certificate |

Another lost property is `remote_provisioning.tee.rkp_only`, which tells if the device only uses RKP. The stock `product` does not set it: leave it alone.

The RestlessOS README says that hardware attestation does not work on a GSI, so measure before fixing.

### Measured on 2026-12-29

- `hostname`, `tee.rkp_only`, `strongbox.rkp_only` and `enable_rkpd` are empty, read with root.
- The stock ROM sets, in `/product/etc/build.prop`: `remote_provisioning.enable_rkpd=true` and `remote_provisioning.hostname=remoteprovisioning.googleapis.com`.
- The secure chip offers RKP: `cmd remote_provisioning list` returns `default`, and `rkpdapp` is installed.
- `ro.product.vendor.*` has Motorola's values. There is nothing to fix in the identity.
- **Test with the stock values**, without the fake manufacturer set by a third-party module: `cmd remote_provisioning certify default` got past the network step and failed with `Failure in CSR v2 generation`.
- The message comes from the manufacturer's KeyMint, while building the request. The cause is unknown. There are equal reports on other Qualcomm devices, without a confirmed solution, even with a locked bootloader ([#1331](https://github.com/crdroidandroid/issue_tracker/issues/1331), [#1292](https://github.com/crdroidandroid/issue_tracker/issues/1292), [#94](https://github.com/beakthoven/TrickyStoreOSS/issues/94)).
- **Risk of turning it on anyway:** the system would keep trying an RKP that fails, which may delay or break the current attestation.
- The secure chip answers `-18` to the request and `-100` (not implemented) to the second attempt, in the old format. `-18` is the same code as in report #1331, on another Android 17 ROM.
- Keystore also failed with `SECURE_HW_COMMUNICATION_FAILED` when creating keys for apps, right after the RKP failure. The test of 2026-12-30 below shows that RKP is not the cause.
- The KeyMint service only mentions these system properties: `ro.boot.vbmeta.device_state`, `ro.build.version.release` and `ro.build.version.security_patch`. Setting the real bootloader state and the stock date on a running system did not change the error.
- StrongBox is not an alternative: the vendor only starts it with `ro.boot.strongbox_support=true`. Do not force it.
- **Closed on the module side.** To reopen: run the same `csr` on the stock ROM with the bootloader unlocked. If it also fails there, the GSI is not the cause.
- The `BASIC` in the README has to be measured again without modules that change attestation.

### Measured on 2026-12-30

A test app made EC and RSA keys. RKP was off, and no module that changes attestation was installed.

| Key | Result |
|:---|:---|
| Without attestation | The secure chip makes the key |
| With attestation | Fails with `SECURE_HW_COMMUNICATION_FAILED` |

- Thus attestation fails without RKP and without these modules. Usual app keys operate correctly.
- The probable cause is that the chip has no attestation key available with the bootloader unlocked. Widevine L1 fails at the same step.

## Similar problems, already checked

| Problem | Situation |
|:---|:---|
| Version and security date that the secure chip receives | TrebleDroid already handles them in `rw-system.sh`. Leave them alone |
| Video profiles | TrebleDroid points to a file that does not exist on this device. The camera fix already corrects it |
| `vendor.qti.camera.provider` crashes once per boot | Harmless. With "Expose Aux cameras" on, the TrebleDroid app [restarts `cameraserver`](https://github.com/TrebleDroid/treble_app/blob/master/app/src/main/java/me/phh/treble/app/Misc.kt) after the first unlock, and the Motorola service aborts on purpose to start again with it. Both return in about 1 s. Leave the option on: it exposes the ultra-wide camera |
| "Device is not certified" by Google | Solved by registering on Google's site, not by a module |
| Widevine | Reports L1, but does not play. See "Protected streaming" |
| Bluetooth AAC audio, USB headphones, taking photos inside apps | There are reports on RestlessOS (#253, #256, #261). Test before adding anything |

## Other modules

This module does not need any other: it does its own mounts and uses `skip_mount`.

| Module | Advice | Reason |
|:---|:---|:---|
| The five old `marvel_*` | Remove | The fixes would be applied twice |
| More than one metamodule | Do not use | KernelSU [accepts only one](https://kernelsu.org/guide/metamodule.html) |
| [NoMount](https://github.com/maxsteeel/nomount) 2.4.1 | Can be used | Tested on this device. It obeys `skip_mount`, and all fixes stay active. The Wild r23 kernel includes its driver |
| NoMount-Suite | Careful: exclude the mounts of this module | It [takes over the mounts of other modules](https://github.com/Bouteillepleine/NoMount-Suite) and undoes them. It does not run on a kernel with the other NoMount |
| Zygisk Next | Can be used | It undoes mounts in some processes. The display fix was made with that in mind |
| `hosts` blockers | Only one | Re-Malwack [asks not to combine it with AdAway](https://github.com/ZG089/Re-Malwack) |
| TrickyStore and similar | Not recommended | They intercept keys and attestation, and prevent a reliable diagnosis |
| Generic "performance", thermal and `build.prop` modules | Do not use | They may fight for the same properties. See "Out of scope" |

### Root suite

Checked on 2026-12-30. Only the first two lines were tested on this device.

| Part | Choice | Reason |
|:---|:---|:---|
| Root | BakaSU 4.2.0-rc3 with the Wild r23 kernel, as in the guide | It is the tested pair. App and kernel must come from the same release |
| Root, newer | BakaSU 1.0.0 with a kernel from [our fork](https://github.com/8-six/GKI_KernelSU_SUSFS) of Wild | Tested on 2026-12-30 with SUSFS 2.4.0 and NoMount 2.4.1. All fixes stay active. There is no public release of this kernel |
| Alternative | Official [KernelSU](https://github.com/tiann/KernelSU/releases) | The original project, with a recent fix for Android 17. Requires a new boot image and testing everything |
| Metamodule | None, or just one | This module does not need it. [meta-overlayfs](https://github.com/KernelSU-Modules-Repo/meta-overlayfs) was archived in October |
| Zygisk | None, or just one | [Zygisk Next 1.5.4](https://github.com/Dr-TSNG/ZygiskNext/releases) requires UAPI 7, and this root has 6. [NeoZygisk 2.4](https://github.com/JingMatrix/NeoZygisk/releases) mentions Android 17 |
| Xposed | [Vector](https://github.com/JingMatrix/Vector/releases), only if a module needs it | Mentions Android 17 |

## Under investigation

| Problem | Hypothesis | Missing |
|:---|:---|:---|
| After a reboot, an app that keeps a key tied to the fingerprint fails until the password is typed | The fingerprint is accepted, but the key is no longer in the Android Keystore (`KeyNotFound`). The app was in the list of a module that intercepts keys, the main suspect | Enroll the fingerprint in the app again without that module, reboot and compare |
| USB headphones, Bluetooth AAC, photos inside apps | The software is ready: USB audio is in the kernel and in the audio policy, and Bluetooth starts its AAC encoder | Test with real headphones |

### Protected streaming

Measured on 2026-12-30 with the public test video and license server of Widevine.

| Mode | Result |
|:---|:---|
| L1, the default | `getProvisionRequest` fails with `cdmError 323`, `oemError 1`. No app can get a license |
| L3, selected by the app | Gets the certificate and the license, and plays 12 s of encrypted 480p video |
| L3 for all apps | Same result. A test mounted an empty file over `/vendor/lib64/liboemcrypto.so` and restarted the Widevine service. The test then removed the mount |

- The secure chip refuses to sign the request of provisioning 4.0. The unlocked bootloader is the probable cause, as in [reports from other devices](https://xdaforums.com/t/fix-widevine-l1-unlocked-bootloader.4731374/).
- The known method to get L1 again uses a keybox from another device. It is out of scope.
- The `streaming` fix uses L3 for all apps. It mounts `/dev/null` over the L1 library, because Widevine loads this library again for each app. Thus the mount must stay.

### Fingerprint sheet over the 3-button bar

Measured on 2026-12-29, with a screen height of 2772 px:

| Element | Vertical position |
|:---|:---|
| Icon, over the sensor | 2398 to 2610 |
| Navigation bar | 2637 to 2772 |
| Help text (`indicator`) | 2678 to 2722, inside the bar |

- The sensor and the bar have consistent sizes. The display fix is not involved.
- The cause is the SystemUI layout: the text is 24 dp below the icon, without considering the bar. There are only 27 px between them.
- Those 24 dp are written directly in the [layout](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/packages/SystemUI/res/layout/biometric_prompt_one_pane_layout.xml), but the text has its own style, `TextAppearance.AuthCredential.Indicator`. The module replaces it, only in portrait, and moves the text up over the icon with `translationY`.
- That space was only 68 px high, and the text looked attached to the title and to the icon. In v1.8.1, the text goes from 2286 to 2330: 16 dp under the last line of the app and 24 dp over the icon.
- The space over the text changed with the app. Without a description, as in 1Password, SystemUI shows an empty view of 68 px (`customized_view_container`). Its height has no resource to change.
- The common space (`biometric_prompt_top_scroll_view_bottom_padding`) is thus 89 px. The styles of the description, of the list and of the "More options" content add the 68 px that the empty view gives to the others.
- Measured on the phone on 2026-12-30: 45 px over the text and 68 px under it with only a title, with a subtitle, with a short or long description and with a list. The "More options" content was not tested, because Android permits it only to system apps.
- SystemUI writes this text in the language of the system. The app writes the other lines.
- A separate APK for Vector is no longer needed.
- SUSFS 2.4.0 hides the mounts from the apps that have "Umount modules" in KernelSU. This is the default, and SystemUI is one of these apps. Thus it opens the original file, and the text goes back into the bar.
- Measured on the phone on 2026-12-30: a NoMount rule for the same file puts the text at 2286 to 2330 again. The rule must point to the module folder, because NoMount cannot map a file from tmpfs.
- Without NoMount, set "Umount modules" to off for SystemUI in the manager. Only the manager can change it. This was not tested.
- The "Tall" overlay is not affected, because the zygote opens it before it starts the apps.

## LineageOS 24

Compared on 2026-12-31: the files of LineageOS 24.0-20261210 by eyzner (`arm64_buN4`) against RestlessOS 17.0.0-202611021750. No test on the phone.

| Fix | Result |
|:---|:---|
| `display` | Same names for all replaced resources. There is no "Wide" cutout, so v2.1 uses "Double", which both ROMs have |
| `sms` | The ROM sends the same message through AIDL, one time for each start of `vendor.qcrild` and `vendor.qcrild2`. The fix sees this and stops |
| `camera` | `rw-system.sh` makes the same copy of the driver, and `cameraserver` reads the same property |
| `network`, `volte`, `gestures` | Same signatures for the Android methods that the helpers call |
| `refresh-rate` | Same text from SurfaceFlinger, and same key in the TrebleDroid app |
| `tap-wake` | Same names in the text that the helper reads from SystemUI and from the window service |
| `fingerprint`, `streaming`, `charge-limit`, `dc-dimming` | They use only vendor and kernel files, which the ROM does not change |

## Risks in v1.0

- **Boot time:** KernelSU waits up to 10 s for `post-fs-data.sh`. With everything in one module, measure the total of fingerprint, display and camera. The report shows it.
- **`setprop` in `post-fs-data`:** it can block the boot. Use `resetprop -n`.
- **Duplicates:** if an old module is still active, the mounts happen twice. Each fix checks this first.

## Out of scope

| Item | Reason |
|:---|:---|
| Forging attestation or using leaked keys | It forges the identity of another device, and Google revokes the keys |
| Stock fingerprint in the system | It does not change `DEVICE`, and may affect the boot and updates |
| eSIM and RCS | The modem refuses the commands, and RCS depends on the messaging app |
| IMS APK | It is third-party, and the ROM already installs it |
| Dolby, Moto camera, Smart Connect, Moto AI | They depend on Motorola's system |
| Turning off thermal control, cleaning RAM, `build.prop` lists | They make things worse or have no effect |

## Data to collect

```bash
# TrebleDroid options
adb shell "getprop | grep -E 'persist.sys.phh|persist.dbg'"

# Display, charging and touch: only names and rates
adb shell "dumpsys display | grep -oE '(fps|peakRefreshRate|vsync)=[0-9.]+' | sort -u"
adb shell "su -c 'ls /sys/class/touchscreen/primary/ /sys/class/power_supply/*/ /sys/class/backlight/*/'"
```

## Sources

- RKP: [a GSI replaces the properties, and the order in which the identity is read](https://android.googlesource.com/platform/hardware/interfaces/+/refs/heads/main/security/keymint/aidl/vts/functional/KeyMintAidlTestBase.cpp), [empty means off](https://android.googlesource.com/platform/packages/modules/RemoteKeyProvisioning/+/8e62152), [where the property is read](https://android.googlesource.com/platform/packages/modules/RemoteKeyProvisioning/+/refs/heads/main/app/src/com/android/rkpdapp/utils/Settings.java), [documentation](https://source.android.com/docs/core/ota/modular-system/remote-key-provisioning)
- [Play Integrity levels](https://developer.android.com/google/play/integrity/verdicts)
- TrebleDroid: [app options](https://github.com/TrebleDroid/treble_app/blob/master/app/src/main/java/me/phh/treble/app/Misc.kt), [`rw-system.sh`](https://github.com/TrebleDroid/device_phh_treble/blob/android-17.0/rw-system.sh)
- [KernelSU modules](https://kernelsu.org/guide/module.html)
- [RestlessOS](https://github.com/cawilliamson/treble_restlessos)

## Motorola gestures

Measured on 2026-12-30. The `gestures` fix is a prototype and is off by default.

- An overlay cannot connect these sensors to SystemUI. Doze only accepts one-shot sensors, and `chopchop`, `ltv`, `lts` and `tap` are of the special-trigger type.
- The twist for the camera is the exception. Android already uses this sensor, and `camera_gesture_disabled` controls it.
- The five sensors accept a listener. The flashlight, the wake and Do Not Disturb work when a command starts them.
- `lts` sent one event when the phone moved. The other movements are not tested.
- The listener used no CPU time in 40 seconds with the screen off. It uses about 10 MB of memory.
- Not tested: the ringtone of a real call, the screenshot and the battery use of the sensors.
