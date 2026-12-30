PID_FILE=$STATE_DIR/gestures.pid
OWNER_FILE=$STATE_DIR/gestures.owner
DND_MARK=$STATE_DIR/gestures.dnd

# The pid can belong to another process after a reboot.
is_running() {
  pid=$(cat "$PID_FILE" 2> /dev/null)
  [ -n "$pid" ] && [ "$(cat "/proc/$pid/comm" 2> /dev/null)" = motogestures ]
}

# Keeps a mode that the user set.
start_dnd() {
  [ "$(settings get global zen_mode)" = 0 ] || return 0
  touch "$DND_MARK"
  cmd notification set_dnd priority > /dev/null
}

stop_dnd() {
  [ -e "$DND_MARK" ] || return 0
  cmd notification set_dnd off > /dev/null && state_unset gestures.dnd
}
