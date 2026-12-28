[ "$ARCH" = arm64 ] || abort "Somente arm64"
[ "$(getprop ro.board.platform)" = volcano ] || abort "Somente Edge 70 Fusion (volcano)"
