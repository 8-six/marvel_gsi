MODDIR=$MODPATH
. "$MODPATH/lib/common.sh"
. "$MODPATH/lib/conflicts.sh"
. "$MODPATH/features/fingerprint/hal.sh"

MODULES=/data/adb/modules
UPDATES=/data/adb/modules_update
INSTALLED=$MODULES/$MODID

[ "$ARCH" = arm64 ] || abort "! Only arm64 is supported"
[ "$(getprop ro.board.platform)" = volcano ] || abort "! Only the Motorola Edge 70 Fusion is supported"
[ "$KSU" = true ] || ui_print "! Tested only with KernelSU"

# The first v1.0 build kept its settings inside the module folder, under Portuguese names.
migrate_preview() {
  [ -f "$INSTALLED/partes" ] || return 0
  ui_print "- Moving the settings to $DATA_DIR"

  for old in $(cat "$INSTALLED/partes"); do
    from=$INSTALLED/$old
    new=$old
    [ "$old" = rede ] && new=network

    if [ ! -e "$from/disable" ]; then
      config_set "$new.enabled" 1
    elif [ "$(cat "$from/disable")" != auto ]; then
      config_set "$new.enabled" 0
    fi

    [ -e "$from/gravou" ] && touch "$STATE_DIR/$new.changed"
  done

  [ -e "$INSTALLED/fingerprint/keep_mount" ] && config_set fingerprint.keep_mounts 1
  [ -e "$INSTALLED/sms/force" ] && config_set sms.force 1

  for slot in 0 1; do
    [ -e "$INSTALLED/rede/feito.$slot" ] && touch "$STATE_DIR/network.done.$slot"
  done

  return 0
}

remove_legacy_modules() {
  for entry in $LEGACY_MODULES; do
    feature=${entry%%:*}
    id=${entry#*:}

    for dir in "$MODULES/$id" "$UPDATES/$id"; do
      [ -d "$dir" ] || continue

      if [ -e "$dir/disable" ] && [ ! -e "$dir/remove" ] && [ ! -d "$INSTALLED" ]; then
        config_set "$feature.enabled" 0
      fi

      touch "$dir/remove"
      ui_print "- $id will be removed on the next boot"
    done
  done
}

migrate_preview
remove_legacy_modules

for feature in $FEATURES; do
  state_unset "$feature.tries"

  if [ "$(config_get "$feature.enabled")" = auto ]; then
    config_unset "$feature.enabled"
    ui_print "- $feature: turned on again"
  fi

  is_on "$feature.enabled" || ui_print "- $feature: off"
done

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/features/sms/atel_ready" 0 0 0755
set_perm "$MODPATH/features/tap-wake/tapwake" 0 0 0755
set_perm "$MODPATH/features/refresh-rate/touchrate" 0 0 0755
set_perm "$MODPATH/features/gestures/motogestures" 0 0 0755

if [ "$(sha256_of "$HAL")" != "$HAL_SHA256" ]; then
  ui_print "! Fingerprint driver from another firmware: that fix will stay inactive"
fi

list_conflicts | while IFS= read -r line; do
  ui_print "! $line"
done

ui_print "- Reboot twice: some fixes only apply on the second boot"
