#!/system/bin/sh

MODDIR=${0%/*}
. "$MODDIR/lib/common.sh"

for FEATURE in $FEATURES; do
  script=$MODDIR/features/$FEATURE/service.sh

  [ -f "$script" ] || continue
  is_on "$FEATURE.enabled" || continue
  has_legacy_module "$FEATURE" && continue

  sh "$script" &
done

wait_boot
sleep 60

total=0
active=0
failed=

for FEATURE in $FEATURES; do
  case "$(get_status "$FEATURE")" in
    off) continue ;;
    active*) active=$((active + 1)) ;;
    *) failed="$failed $FEATURE" ;;
  esac

  total=$((total + 1))
done

summary="$active of $total fixes active.${failed:+ Check:$failed.}"
KSU_MODULE=$MODID /data/adb/ksud module config set override.description "$summary" > /dev/null 2>&1
