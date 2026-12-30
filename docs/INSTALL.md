# Install RestlessOS on the XT2605-3

The steps of the installation done on 2026-12-28, with the exact files and settings. **It erases everything on the phone.**

For `marvel_g` with firmware A171SWEH.36-31-2, slot `_a` and an unlocked bootloader. The scripts stop if any of these is different.

## Files

| File | Source | SHA-256 |
|:---|:---|:---|
| Firmware `RETBR_MARVEL_G_A171SWEH.36_31_2…cid50_CFC.xml.zip` | [stockrom.net](https://www.stockrom.net/motorola) | `8211ee5555343c1ae28643a85cdd3f134143f199d3667a8eacc33e4f8466ae02` |
| `RestlessOS-arm64-ab-17.0.0-202611021750.img.xz` | [treble_restlessos](https://github.com/cawilliamson/treble_restlessos/releases/tag/17.0.0-202611021750) | `321e4834585876c3f4e78a93f5ea2176046958cf0292aec3ffc09936f237e81a` |
| `6.1.157-android14-2025-12-BakaSU-AnyKernel3.zip` | [Wild r23](https://github.com/WildKernels/GKI_KernelSU_SUSFS/releases/tag/r23) | `4ab61a1ff3f3a72d222691719162391576da97397bce63c10fbf0e0772f48b53` |
| `BakaSU_v4.2.0-rc3_35262-universal-release.apk` | [Wild r23](https://github.com/WildKernels/GKI_KernelSU_SUSFS/releases/tag/r23) | `38c06e79fe2e0f55fd9bfa167b0e8c1579df1775f50c3822bf30a9ee58499f45` |
| `Magisk-v31.1.apk`, only to build the boot image on the PC | [Magisk](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |
| `marvel-gsi-fix-v1.8.1.zip` | [Releases](https://github.com/8-six/marvel_gsi/releases) | In the `SHA256SUMS` of the release |
| `ims-caf-u-resigned.apk`, downloaded by the phone in step 5 | [treble.phh.me](https://treble.phh.me/ims-caf-u-resigned.apk) | `09a72f205255a5d86b596373a4c85797decad9067beaaf7cee8df1a03d952fe8` |

The BakaSU app and kernel must come from the same release: app 1.0.0 does not load modules with this kernel.

On the PC, use Linux with `adb` and `fastboot` from [Platform-Tools](https://developer.android.com/tools/releases/platform-tools). Extract the firmware into a folder, decompress the ROM with `xz -dk` and build the boot image:

```bash
tools/build-boot.sh firmware/boot.img 6.1.157-android14-2025-12-BakaSU-AnyKernel3.zip Magisk-v31.1.apk boot_bakasu.img
```

The result must be `1bb2c372f9bae2d65d45f933ce736697406da34d617e9f162b2cd8630709c915`.

## 1. Prepare the stock ROM

1. Copy your photos, chats and two-factor codes somewhere else.
2. With root, copy `persist`, `modemst1`, `modemst2`, `fsg_a` and `fsc` to the PC. They contain the IMEI: do not publish them.
3. Activate the eSIM. RestlessOS uses the profile, but cannot activate it.
4. Remove your Google accounts, PIN and fingerprints. Otherwise, the phone may ask for the old account after it is erased.
5. Keep "OEM unlocking" on.

## 2. Go back to the original firmware

```bash
tools/restore-stock.sh firmware check
tools/restore-stock.sh firmware
```

`Fetching super … FAILED` is a harmless warning from `fastboot`. `radio.img` erases `modemst1` and `modemst2`, and the modem creates them again on the first boot.

Before you go on, check both IMEIs with `*#06#`, the signal of each SIM and a call on the stock ROM.

## 3. Write RestlessOS

```bash
tools/install-gsi.sh firmware/vbmeta.img boot_bakasu.img RestlessOS-arm64-ab-17.0.0-202611021750.img
```

At the end, the phone opens the recovery. Choose **Wipe data/factory reset**, and keep the eSIM if it asks.

> Do not use `fastboot -w` or `fastboot erase metadata` instead of the recovery. The system boots once and then stops at "Cannot load Android system" on the next boot.

Skip the accounts, turn on USB debugging and check that the format worked:

```bash
adb shell 'grep " /metadata " /proc/mounts'
```

The line must show `f2fs` or `ext4`. If it shows `tmpfs`, format again in the recovery. Then reboot once before you install anything.

## 4. Root and module

1. Install the BakaSU APK. Its home screen must show `Working`.
2. In **Settings**, turn off `Check beta updates`, `Check module updates` and `Check manager updates`.
3. In **Superuser**, allow Shell if you want to use the commands below.
4. Install the zip and reboot twice.

```bash
adb push marvel-gsi-fix-v1.8.1.zip /data/local/tmp/
adb shell "su -c '/data/adb/ksud module install /data/local/tmp/marvel-gsi-fix-v1.8.1.zip'"
```

The Action button of the module shows the status of each fix.

## 5. Configure

| Item | Where | Value |
|:---|:---|:---|
| 4G and 5G | Automatic, by the `network` fix. If it fails, use the command below | GSM, UMTS, LTE and NR on both SIMs |
| VoLTE | Automatic, by the `volte` fix. If it fails, Network & internet > SIMs > each SIM > Carrier settings overrides | `VoLTE / Vo4G availability` set to `Forced available`, and `Enable overrides` on |
| VoLTE service | System > TrebleDroid Settings > IMS features | `Install IMS APK for Qualcomm vendor`, with internet. Then reboot |
| Cameras | Automatic, by the `camera` fix | Applies after one more reboot |
| Clock | Automatic | Starts at 2026-11-02 and is only set with internet |
| Mobile data | Network & internet > SIMs | Off at first. Roaming is on at first |

```bash
for s in 0 1; do adb shell cmd phone set-allowed-network-types-for-users -s $s 10001001000000000100; done
```

### Sandboxed Google Play

The store of the ROM closes when you open it, so the APKs come from [apps.grapheneos.org](https://apps.grapheneos.org) and are installed from the PC, one folder per package:

| Package | Version | SHA-256 of `base.apk` |
|:---|:---:|:---|
| `com.google.android.gms` | 264032035 | `1bfbf0c0ddab74708e723d1fd9080dc16e8623b161973edcb08b257bddce42f0` |
| `com.android.vending` | 85354840 | `99e272eb43df794fb96c5c60ca5dfc0b7b96b16465e120b00eda374c559ea272` |

```bash
adb install-multiple com.google.android.gms/*.apk
adb install-multiple com.android.vending/*.apk
```

The ROM refuses `com.google.android.gsf` with `GSF installation is not allowed`.

## If something fails

| Problem | What to do |
|:---|:---|
| A script shows `STOPPED` | Do not turn off or reboot the phone. Read the error first |
| "Cannot load Android system" on the second boot | `/metadata` is not formatted: choose **Factory data reset** on that screen |
| Black screen or no boot after installing the module | Wait 3 minutes: the module turns off the fix and reboots. If it does not, hold power and volume down until the phone restarts. Right after the logo, press volume down repeatedly: BakaSU disables all modules |
| Going back to the stock ROM | Repeat step 2 |

Never lock the bootloader with the GSI installed, do not switch to slot `_b`, which has old firmware, and do not write firmware older than 36-31-2.
