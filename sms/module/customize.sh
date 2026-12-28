[ "$ARCH" = arm64 ] || abort "Somente arm64"
[ "$(getprop ro.board.platform)" = volcano ] || abort "Somente Edge 70 Fusion (volcano)"
set_perm "$MODPATH/atel_ready" 0 0 0755
