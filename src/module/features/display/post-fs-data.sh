#!/system/bin/sh
# Mounts the overlays over two that the ROM already has: the simulated "Tall" and "Double" cutouts
# from developer options. The paths must exist without the mounts. Zygisk removes mounts from WebView
# processes, and they crash if the file disappears.

FEATURE=display
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

# RestlessOS and LineageOS both have these two. LineageOS has no "Wide" cutout.
SCREEN_TARGET=/system/product/overlay/DisplayCutoutEmulationTall/DisplayCutoutEmulationTallOverlay.apk
PROMPT_TARGET=/system/product/overlay/DisplayCutoutEmulationDouble/DisplayCutoutEmulationDoubleOverlay.apk
MNT=/mnt/marvel_overlay
NOMOUNT=/data/adb/modules/nomount/bin/nm

fail() {
  umount "$MNT"
  skip "$1"
}

mount_overlay() {
  cp "$MODDIR/features/display/$1" "$MNT/$1" || return 1
  chown 0:0 "$MNT/$1"
  chmod 644 "$MNT/$1"

  # PackageManager cannot read the overlay without this context.
  /system/bin/chcon u:object_r:system_file:s0 "$MNT/$1" && mount --bind "$MNT/$1" "$2"
}

# SUSFS hides the mounts from the apps that have "Umount modules", which is the default. SystemUI is
# one of them. A NoMount rule stays visible, but its source cannot be in tmpfs.
add_rule() {
  [ -x "$NOMOUNT" ] || return 0
  [ ! -e "${NOMOUNT%/bin/nm}/disable" ] || return 0

  "$NOMOUNT" rule add "$2" "$MODDIR/features/display/$1" > /dev/null 2>&1
}

require_gsi
[ -f "$SCREEN_TARGET" ] || skip "the ROM has no $SCREEN_TARGET"

# Before v1.1, the overlay had its own package name. Android deletes the idmap of a package that
# disappears, so it has to forget the old name in a boot without the mount.
if grep -q com.marvel.display.overlay /data/system/overlays.xml; then
  skip "replacing the old overlay, reboot once more"
fi

mkdir -p "$MNT"
mount -t tmpfs -o mode=755 tmpfs "$MNT" || skip "could not mount tmpfs"

mount_overlay MarvelDisplay.apk "$SCREEN_TARGET" || fail "could not mount the overlay"

if is_on display.fingerprint_text && [ ! -f "$PROMPT_TARGET" ]; then
  log_w "the ROM has no $PROMPT_TARGET"
elif is_on display.fingerprint_text; then
  mount_overlay MarvelPrompt.apk "$PROMPT_TARGET" || log_w "could not mount the overlay of the fingerprint text"
  add_rule MarvelPrompt.apk "$PROMPT_TARGET" || log_w "could not add the NoMount rule of the fingerprint text"
fi

log_i "overlay mounted"
set_status pending "waiting for the boot"
