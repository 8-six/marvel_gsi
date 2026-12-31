# Turns off the fixes that touch system files when they break the boot. The caller must source
# lib/common.sh first.
#
# state/<fix>.tries  boots with the fix on since the last one that worked
# state/<fix>.good   hash of the fix in the last boot that worked
# state/<fix>.reason why the module turned the fix off

GUARDED="fingerprint display camera"

is_guarded() {
  case " $GUARDED " in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

fix_hash() {
  cat "$MODDIR/features/$1"/* 2> /dev/null | sha256sum | cut -d' ' -f1
}

is_on_trial() {
  [ "$(cat "$STATE_DIR/$1.good" 2> /dev/null)" != "$(fix_hash "$1")" ]
}

# With a black screen, the only way out is to hold the buttons, and the bootloader reports it.
was_forced_reboot() {
  [ "$(getprop ro.boot.bootreason)" != reboot ]
}

# Fails when the fix must not run in this boot.
boot_guard() {
  tries=$(cat "$STATE_DIR/$FEATURE.tries" 2> /dev/null || echo 0)

  if [ "$tries" -ge 2 ]; then
    turn_off "2 boots did not finish"
  elif [ "$tries" = 1 ] && is_on_trial "$FEATURE" && was_forced_reboot; then
    turn_off "the first boot with it did not finish"
  else
    echo $((tries + 1)) > "$STATE_DIR/$FEATURE.tries"
    return 0
  fi

  state_unset "$FEATURE.tries"
  return 1
}

fixes_in_this_boot() {
  for fix in $GUARDED; do
    [ -e "$STATE_DIR/$fix.tries" ] && echo "$fix"
  done
}

boot_worked() {
  for fix in $(fixes_in_this_boot); do
    fix_hash "$fix" > "$STATE_DIR/$fix.good"
    state_unset "$fix.tries"
  done

  state_unset guard.rebooted
}

# Names that appear in a crash caused by the fix
crash_clue() {
  case "$1" in
    fingerprint) echo 'libgf_hal' ;;
    display) echo 'DisplayCutoutEmulation(Tall|Double)|Marvel(Display|Prompt)|MarvelBar' ;;
    camera) echo 'com\.qti\.chi\.override' ;;
  esac
}
