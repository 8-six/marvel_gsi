list_conflicts() {
  metamodules=0

  for dir in /data/adb/modules/*/; do
    dir=${dir%/}
    id=${dir##*/}

    [ -f "$dir/module.prop" ] || continue
    [ -e "$dir/disable" ] && continue
    [ -e "$dir/remove" ] && continue

    if grep -qE '^metamodule=(1|true)' "$dir/module.prop"; then
      metamodules=$((metamodules + 1))
    fi

    case "$id" in
      marvel_fps_fix | marvel_sms_fix | marvel_tap_wake | marvel_display_fix | marvel_camera_fix)
        echo "$id is an old version of this module: remove it"
        ;;
      tricky_store)
        echo "$id intercepts keys: apps may lose fingerprint login after a reboot"
        ;;
      meta-nomount)
        echo "$id can take over mounts: exclude this module from it"
        ;;
    esac
  done

  if [ "$metamodules" -gt 1 ]; then
    echo "$metamodules metamodules are active: KernelSU supports only one"
  fi
}
