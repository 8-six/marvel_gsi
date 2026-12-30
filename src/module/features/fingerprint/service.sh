#!/system/bin/sh

FEATURE=fingerprint
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/fingerprint/hal.sh"

MNT=$MODDIR/features/fingerprint/mnt

service_pid() {
  pid=$(getprop "init.svc_debug_pid.$HAL_SERVICE")
  [ -n "$pid" ] || pid=$(pidof "${HAL##*/}")
  echo "${pid%% *}"
}

shim_loaded() {
  pid=$(service_pid)
  [ -n "$pid" ] && grep -q libgf_hal "/proc/$pid/maps"
}

remove_mounts() {
  before=$(service_pid)

  umount -l "$HAL"
  umount -l "$SHIM"
  umount -l "$MNT"

  if grep -qE " ($HAL|$SHIM|$MNT) " /proc/mounts; then
    log_w "some mounts are still there"
  else
    log_i "mounts removed"
  fi

  sleep 5

  if [ "$(service_pid)" != "$before" ] || [ ! -d "/proc/$before" ]; then
    log_e "the service restarted without the library"
    set_status error "the service restarted, reboot to recover"
  fi
}

wait_boot
sleep 20
boot_guard_clear

[ -e "$STATE_DIR/fingerprint.mounted" ] || exit 0

if ! shim_loaded; then
  log_w "the service started before the module, restarting it"
  setprop ctl.restart "$HAL_SERVICE"
  sleep 8
fi

if shim_loaded && [ "$(getprop vendor.hw.fingerprint.status)" = ok ]; then
  log_i "service running with the library"
  set_status active

  # Apps can detect the mounts. Without them, the fix is lost if the service restarts.
  is_on fingerprint.keep_mounts || remove_mounts
else
  turn_off "the fingerprint service did not start"
fi

logcat -d -s marvel_fps:* >> "$(log_file)" 2> /dev/null
