FORCE_MODE=1035 # Debug code of SurfaceFlinger. The "Force FPS" option of the Treble app uses it too.
TREBLE_SETTINGS=/data/data/me.phh.treble.app/shared_prefs/me.phh.treble.app_preferences.xml

PID_FILE=$STATE_DIR/refresh-rate.pid

# Prints the id of the mode with the rate $1.
mode_id() {
  dumpsys SurfaceFlinger | sed -n "s/.*{id=\([0-9]*\), .*vsyncRate=$1\.00.*/\1/p" | head -n 1
}

# The pid can belong to another process after a reboot.
is_running() {
  pid=$(cat "$PID_FILE" 2> /dev/null)
  [ -n "$pid" ] && [ "$(cat "/proc/$pid/comm" 2> /dev/null)" = touchrate ]
}

force_mode() {
  service call SurfaceFlinger $FORCE_MODE i32 "$1" > /dev/null
}

# After a release, the panel keeps the last forced rate. Thus the high rate comes first.
restore_rate() {
  high=$(mode_id 144)
  [ -n "$high" ] && force_mode "$high"

  forced=$(sed -n 's/.*name="key_misc_display_fps">\([0-9-]*\)<.*/\1/p' "$TREBLE_SETTINGS" 2> /dev/null)
  force_mode "${forced:--1}"
}
