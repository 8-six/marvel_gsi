#!/system/bin/sh

FEATURE=tap-wake
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

GESTURE=/sys/class/touchscreen/primary/gesture

# The driver reads decimal values.
GESTURE_FINGER=17
GESTURE_DOUBLE_TAP=49

EXIT_CODE=$STATE_DIR/tap-wake.exit

listen() {
  set --
  is_on tap-wake.finger_wake || set -- "$@" --no-finger-wake
  is_on tap-wake.double_tap_sleep || set -- "$@" --no-sleep
  is_on tap-wake.pocket_check || set -- "$@" --no-pocket-check

  echo $GESTURE_FINGER > "$GESTURE"
  echo $GESTURE_DOUBLE_TAP > "$GESTURE"

  # The pipe would hide the exit code of the listener.
  {
    "$MODDIR/features/tap-wake/tapwake" "$@" 2>&1
    echo $? > "$EXIT_CODE"
  } | log_stream

  return "$(cat "$EXIT_CODE")"
}

require_gsi
wait_boot
sleep "${START_DELAY:-10}"

[ -w "$GESTURE" ] || skip "gesture control not found"

set_status active
supervise listen
