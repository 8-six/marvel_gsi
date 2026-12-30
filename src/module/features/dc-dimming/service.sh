#!/system/bin/sh
# The display driver turns DC dimming off every time the screen turns on.

FEATURE=dc-dimming
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/dc-dimming/panel.sh"

SCREEN=debug.tracing.screen_state
SCREEN_ON=2

# Android reports the screen before the panel finishes starting, which turns DC dimming off again.
# So check for about 3 s.
CHECKS=6

require_gsi
[ -e "$PANEL_STATE" ] || skip "the panel has no DC dimming"
wait_boot

# Only the last copy keeps running, if the fix is turned off and on again.
echo $$ > "$STATE_DIR/dc-dimming.pid"

keep_running() {
  is_on dc-dimming.enabled && [ ! -e "$MODDIR/disable" ] && [ "$(cat "$STATE_DIR/dc-dimming.pid")" = $$ ]
}

report() {
  [ "$1" != "$last" ] || return
  last=$1

  if [ "$1" = 0 ]; then
    log_i "on"
    set_status active
  else
    log_e "the panel refused it"
    set_status error "the panel refused it"
  fi
}

last=
[ "$(getprop $SCREEN)" = $SCREEN_ON ] || set_status pending "waiting for the screen"

checks=$CHECKS

while keep_running; do
  screen=$(getprop $SCREEN)

  if [ "$screen" = $SCREEN_ON ] && [ "$checks" -gt 0 ]; then
    checks=$((checks - 1))

    if set_dc 1; then
      report 0
    elif [ "$checks" = 0 ]; then
      report 1
    fi

    sleep 0.5
    continue
  fi

  checks=$CHECKS

  # Sleeps until Android changes the property.
  resetprop -w $SCREEN "$screen" > /dev/null 2>&1 || sleep 10
done
