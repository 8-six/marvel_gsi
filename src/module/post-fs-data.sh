#!/system/bin/sh
# KernelSU waits up to 10 s for this script. Never call setprop here: it blocks the boot.

MODDIR=${0%/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/lib/guard.sh"

started=$(uptime_s)

# cli.sh compares this copy with the current settings, to ask for a reboot.
rm -rf /data/adb/marvel_gsi_fix/state/booted
cp -r "$CONFIG_DIR" "$STATE_DIR/booted"

for FEATURE in $FEATURES guard; do
  [ -f "$(log_file)" ] && mv "$(log_file)" "$(log_file).old"
done

for FEATURE in $FEATURES; do
  state_unset "$FEATURE.status"

  if ! is_on "$FEATURE.enabled"; then
    state_unset "$FEATURE.good"
    state_unset "$FEATURE.tries"

    if [ "$(config_get "$FEATURE.enabled")" = auto ]; then
      set_status off "$(cat "$STATE_DIR/$FEATURE.reason" 2> /dev/null)"
    else
      set_status off
    fi
    continue
  fi

  if has_legacy_module "$FEATURE"; then
    log_w "the old standalone module is still active"
    set_status inactive "remove the old module"
    continue
  fi

  is_guarded "$FEATURE" && ! boot_guard && continue

  # Not sourced, because skip() exits.
  script=$MODDIR/features/$FEATURE/post-fs-data.sh
  [ -f "$script" ] && sh "$script"
done

echo $(($(uptime_s) - started)) > "$STATE_DIR/post-fs-data.seconds"
