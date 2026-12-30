#!/system/bin/sh

FEATURE=gestures
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/gestures/helper.sh"

GESTURES="chop lift flip silence back-tap"
EXIT_CODE=$STATE_DIR/gestures.exit

listen() {
  # A change of the options stops this service and starts another one.
  [ "$(cat "$OWNER_FILE" 2> /dev/null)" = $$ ] || return 0

  # The pipe would hide the exit code of the helper.
  {
    "$MODDIR/features/gestures/motogestures" "$MODDIR/features/gestures/act.sh" $enabled 2>&1 &
    echo $! > "$PID_FILE"
    wait $!
    echo $? > "$EXIT_CODE"
  } | log_stream

  return "$(cat "$EXIT_CODE")"
}

require_gsi
wait_boot

if is_running; then
  set_status active
  exit 0
fi

enabled=
for gesture in $GESTURES; do
  is_on "gestures.$gesture" && enabled="$enabled $gesture"
done
[ -n "$enabled" ] || skip "all gestures are off"

log_i "starting:$enabled"
echo $$ > "$OWNER_FILE"
set_status active
supervise listen
