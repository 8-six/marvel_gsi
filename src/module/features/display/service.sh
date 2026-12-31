#!/system/bin/sh
# The margins are not in the APK because Zygisk Next removes the mount inside SystemUI, which then
# crashes in a loop when it reads them. Android drops these overlays on every boot, and SystemUI
# reads them only when it starts.

FEATURE=display
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"

SIDE_PX=45
BOTTOM_PX=31     # 144 px bar - 62 px icons - 2 * 31 px = 20 px on top
PROMPT_GAP_PX=89 # Over the fingerprint icon. MarvelPrompt.apk adds 68 px more.

is_gsi || exit 0

set -- MarvelBarSide rounded_corner_content_padding $SIDE_PX \
  MarvelBarBottom status_bar_bottom_aligned_margin_rotation_0 $BOTTOM_PX

if is_on display.fingerprint_text; then
  set -- "$@" MarvelPromptGap biometric_prompt_top_scroll_view_bottom_padding $PROMPT_GAP_PX
fi

# Prints when the margins were applied, in 1/100 s since boot, like /proc/<pid>/stat.
applied_at=$(
  CLASSPATH=$MODDIR/features/display/bar.jar app_process / Bar "$@" 2> /dev/null
)

until [ "$(getprop sys.boot_completed)" = 1 ]; do
  sleep 1
done

systemui=$(pidof com.android.systemui)

if [ -z "$applied_at" ]; then
  log_e "could not apply the status bar margins"
elif [ -n "$systemui" ] && [ "$(awk '{ print $22 }' "/proc/$systemui/stat")" -le "$applied_at" ]; then
  log_i "status bar margins applied late, restarting SystemUI"
  kill "$systemui"
else
  log_i "status bar margins applied"
fi

sleep 20

case "$(get_status display)" in
  pending*) ;;
  *) exit 0 ;;
esac

overlay_active() {
  cmd overlay list --user 0 | grep -qF "[x] com.android.internal.display.cutout.emulation.$1"
}

if is_on display.fingerprint_text && ! overlay_active double; then
  log_w "overlay of the fingerprint text not applied"
fi

if overlay_active tall; then
  log_i "overlay active"
  set_status active
else
  log_w "overlay not applied"
  set_status inactive "overlay not applied, reboot once more"
fi
