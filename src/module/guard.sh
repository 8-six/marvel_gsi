#!/system/bin/sh
# Checks if the screen works after the boot. sys.boot_completed is not enough: Android also sets it
# when no app can start and the screen stays black.

FEATURE=guard
MODDIR=${0%/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/lib/guard.sh"

# Counted in checks and not in seconds, because the clock goes on while the phone is suspended.
CHECK_DELAY=${CHECK_DELAY:-3}
STABLE_CHECKS=7  # 20 s with the same SystemUI process
SCREEN_CHECKS=40 # 2 min after Android says that the boot is complete
BOOT_CHECKS=200  # 10 min, because the first boot after a ROM update is slow

CRASH_LOG=$LOG_DIR/guard-crash.txt

screen_works() {
  systemui=$(/system/bin/pidof com.android.systemui)
  [ -n "$systemui" ] || return 1

  # The lock screen also has the focus. Nothing has it when the home screen does not open.
  case "$(timeout 10 dumpsys window displays | grep -m 1 mCurrentFocus=)" in
    *=null) ! dumpsys power | grep -q mWakefulness=Awake ;;
  esac
}

wait_for_screen() {
  boot_checks=0
  screen_checks=0
  stable=0
  previous=

  while [ "$boot_checks" -lt "$BOOT_CHECKS" ] && [ "$screen_checks" -lt "$SCREEN_CHECKS" ]; do
    if [ "$(getprop sys.boot_completed)" != 1 ]; then
      boot_checks=$((boot_checks + 1))
    else
      screen_checks=$((screen_checks + 1))

      if ! screen_works; then
        stable=0
      elif [ "$systemui" = "$previous" ]; then
        stable=$((stable + 1))
      else
        stable=1
      fi

      previous=$systemui
      [ "$stable" -ge "$STABLE_CHECKS" ] && return 0
    fi

    sleep "$CHECK_DELAY"
  done

  return 1
}

recover() {
  fixes=$(fixes_in_this_boot)

  if [ -z "$fixes" ]; then
    log_w "the screen does not work, but no fix that could cause it is on"
    return
  fi

  logcat -d -b crash | grep -E '>>>|Abort message|FATAL EXCEPTION|Process:|Caused by' | tail -n 100 > "$CRASH_LOG"

  suspects=
  for fix in $fixes; do
    grep -qE "$(crash_clue "$fix")" "$CRASH_LOG" && suspects="$suspects $fix"
  done

  for FEATURE in ${suspects:-$fixes}; do
    turn_off "the screen did not work after the boot"
    state_unset "$FEATURE.tries"
  done

  FEATURE=guard
  log_e "the screen does not work, turned off:" ${suspects:-$fixes}

  if [ -e "$STATE_DIR/guard.rebooted" ]; then
    log_w "already rebooted once, not rebooting again"
    return
  fi

  touch "$STATE_DIR/guard.rebooted"
  sync
  /system/bin/reboot
}

if wait_for_screen; then
  log_i "the screen works"
  boot_worked
else
  recover
fi
