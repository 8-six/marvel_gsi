#!/system/bin/sh
# Makes the fingerprint service load libgf_hal.so (src/native/fingerprint).

FEATURE=fingerprint
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/fingerprint/hal.sh"

MNT=$MODDIR/features/fingerprint/mnt

fail() {
  umount "$MNT"
  skip "$1"
}

# KernelSU runs this script with busybox, whose stat does not know %C.
copy_context() {
  /system/bin/chcon "$(/system/bin/stat -c %C "$1")" "$2"
}

state_unset fingerprint.mounted

require_gsi
boot_guard

[ "$(sha256_of "$HAL")" = "$HAL_SHA256" ] || skip "fingerprint driver from another firmware"
grep -q AIBinder_Class_define "$AIDL" || skip "incompatible fingerprint library"
[ "$(cat /mnt/vendor/persist/fps/vendor_id)" = egis ] || skip "the sensor is not from Egis"

# tmpfs because /data is nosuid, which would block the SELinux domain change of the service.
mkdir -p "$MNT"
mount -t tmpfs -o mode=755 tmpfs "$MNT" || skip "could not mount tmpfs"

cp "$HAL" "$MNT/hal" || fail "could not copy the driver"
printf libgf_hal.so | dd of="$MNT/hal" bs=1 seek=$HAL_PATCH_OFFSET conv=notrunc 2> /dev/null
[ "$(sha256_of "$MNT/hal")" = "$HAL_PATCHED_SHA256" ] || fail "could not patch the driver"

cp "$MODDIR/features/fingerprint/libgf_hal.so" "$MNT/lib" || fail "could not copy the library"

chown 0:2000 "$MNT/hal"
chmod 755 "$MNT/hal"
chown 0:0 "$MNT/lib"
chmod 644 "$MNT/lib"

copy_context "$HAL" "$MNT/hal" || fail "could not set the SELinux context"
copy_context "$SHIM" "$MNT/lib" || fail "could not set the SELinux context"

mount --bind "$MNT/lib" "$SHIM" || fail "could not mount the library"

if ! mount --bind "$MNT/hal" "$HAL"; then
  umount "$SHIM"
  fail "could not mount the driver"
fi

touch "$STATE_DIR/fingerprint.mounted"
log_i "driver mounted"
set_status pending "waiting for the boot"
