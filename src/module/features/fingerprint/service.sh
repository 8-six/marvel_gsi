#!/system/bin/sh

FEATURE=fingerprint
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/fingerprint/hal.sh"

MAX_RECOVERIES=5

service_pid() {
  pid=$(getprop "init.svc_debug_pid.$HAL_SERVICE")
  [ -n "$pid" ] || pid=$(pidof "${HAL##*/}")
  echo "${pid%% *}"
}

# Only while mounted: without the mount, the library has another path in maps.
shim_loaded() {
  pid=$(service_pid)
  [ -n "$pid" ] && grep -q libgf_hal "/proc/$pid/maps" 2> /dev/null
}

restart_service() {
  setprop ctl.restart "$HAL_SERVICE"
  sleep 8
}

works() {
  shim_loaded && [ "$(getprop vendor.hw.fingerprint.status)" = ok ]
}

remove_mounts() {
  good_pid=$(service_pid)
  unmount_driver

  if grep -qE " ($HAL|$SHIM|$MNT) " /proc/mounts; then
    log_w "some mounts are still there"
  else
    log_i "mounts removed"
  fi
}

wait_exit() {
  while [ "$(service_pid)" = "$good_pid" ]; do
    # Sleeps until init changes the property.
    resetprop -w "init.svc_debug_pid.$HAL_SERVICE" "$good_pid" > /dev/null 2>&1 || sleep 30
  done
}

recover() {
  mount_driver || return 1
  shim_loaded || restart_service
  works
}

# Without the mounts, a service that restarts comes back without the library.
keep_working() {
  recoveries=0
  last=0

  while :; do
    wait_exit

    [ -z "$(getprop sys.powerctl)" ] || return
    [ ! -e "$MODDIR/disable" ] || return
    is_on fingerprint.enabled || return

    [ $(($(uptime_s) - last)) -ge 600 ] && recoveries=0
    recoveries=$((recoveries + 1))
    last=$(uptime_s)
    log_w "the service restarted without the library"

    if [ "$recoveries" -gt "$MAX_RECOVERIES" ] || ! recover; then
      unmount_driver 2> /dev/null
      log_e "could not recover"
      set_status error "the service restarted, reboot to recover"
      return
    fi

    log_i "recovered"
    remove_mounts
  done
}

wait_boot
sleep 20

[ -e "$STATE_DIR/fingerprint.mounted" ] || exit 0

if ! shim_loaded; then
  log_w "the service started before the module, restarting it"
  restart_service
fi

works && started=1 || started=0
logcat -d -s marvel_fps:* >> "$(log_file)" 2> /dev/null

if [ "$started" = 0 ]; then
  turn_off "the fingerprint service did not start"
  exit 0
fi

log_i "service running with the library"
set_status active

# Apps can detect the mounts.
is_on fingerprint.keep_mounts && exit 0

remove_mounts
keep_working
