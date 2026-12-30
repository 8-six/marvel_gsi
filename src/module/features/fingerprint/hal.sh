HAL=/vendor/bin/hw/android.hardware.biometrics.fingerprint-service-rbs
HAL_SHA256=53ddd0b5e1ce475e8a99e9401ab1bd3f08a808539455fe176a11b4582cfcad93
HAL_SERVICE=ets_hal

# The same file with one library name, at this offset, replaced by libgf_hal.so.
HAL_PATCH_OFFSET=15399
HAL_PATCHED_SHA256=ea759558fae511ecf8db70cf59be91a06e96e7280cdde302095846075615cdb4

SHIM=/vendor/lib64/libgf_hal.so
AIDL=/vendor/lib64/android.hardware.biometrics.fingerprint-V3-ndk.so

sha256_of() {
  sha256sum "$1" 2> /dev/null | cut -d' ' -f1
}

MNT=$MODDIR/features/fingerprint/mnt

# KernelSU runs the scripts with busybox, whose stat does not know %C.
copy_context() {
  /system/bin/chcon "$(/system/bin/stat -c %C "$1")" "$2"
}

prepare_driver() {
  cp "$HAL" "$MNT/hal" || return 1
  printf libgf_hal.so | dd of="$MNT/hal" bs=1 seek=$HAL_PATCH_OFFSET conv=notrunc 2> /dev/null
  [ "$(sha256_of "$MNT/hal")" = "$HAL_PATCHED_SHA256" ] || return 1

  cp "$MODDIR/features/fingerprint/libgf_hal.so" "$MNT/lib" || return 1

  chown 0:2000 "$MNT/hal"
  chmod 755 "$MNT/hal"
  chown 0:0 "$MNT/lib"
  chmod 644 "$MNT/lib"

  copy_context "$HAL" "$MNT/hal" && copy_context "$SHIM" "$MNT/lib"
}

unmount_driver() {
  umount -l "$HAL"
  umount -l "$SHIM"
  umount -l "$MNT"
}

mount_driver() {
  # tmpfs because /data is nosuid, which would block the SELinux domain change of the service.
  mkdir -p "$MNT"
  mount -t tmpfs -o mode=755 tmpfs "$MNT" || return 1

  prepare_driver && mount --bind "$MNT/lib" "$SHIM" && mount --bind "$MNT/hal" "$HAL" && return 0

  unmount_driver 2> /dev/null
  return 1
}
