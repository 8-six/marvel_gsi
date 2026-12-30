#!/system/bin/sh
# Mounts the display overlay over one that the ROM already has: the simulated "Tall" cutout from
# developer options. The path must exist without the mount. Zygisk removes mounts from WebView
# processes, and they crash if the file disappears.

FEATURE=display
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

TARGET=/system/product/overlay/DisplayCutoutEmulationTall/DisplayCutoutEmulationTallOverlay.apk
MNT=/mnt/marvel_overlay
OVERLAY=$MNT/MarvelDisplay.apk

fail() {
  umount "$MNT"
  skip "$1"
}

require_gsi
[ -f "$TARGET" ] || skip "the ROM has no $TARGET"

# Before v1.1, the overlay had its own package name. Android deletes the idmap of a package that
# disappears, so it has to forget the old name in a boot without the mount.
if grep -q com.marvel.display.overlay /data/system/overlays.xml; then
  skip "replacing the old overlay, reboot once more"
fi

boot_guard

mkdir -p "$MNT"
mount -t tmpfs -o mode=755 tmpfs "$MNT" || skip "could not mount tmpfs"

cp "$MODDIR/features/display/MarvelDisplay.apk" "$OVERLAY" || fail "could not copy the overlay"
chown 0:0 "$OVERLAY"
chmod 644 "$OVERLAY"

# PackageManager cannot read the overlay without this context.
/system/bin/chcon u:object_r:system_file:s0 "$OVERLAY" || fail "could not set the SELinux context"
mount --bind "$OVERLAY" "$TARGET" || fail "could not mount the overlay"

log_i "overlay mounted"
set_status pending "waiting for the boot"
