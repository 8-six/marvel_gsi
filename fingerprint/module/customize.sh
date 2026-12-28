. "$MODPATH/common.sh"
[ "$ARCH" = arm64 ] || abort "Somente arm64"
[ "$(getprop ro.board.platform)" = volcano ] || abort "Somente Edge 70 Fusion (volcano)"
[ "$(sha $HAL)" = "$HAL_SHA" ] || abort "Driver de digital diferente do esperado: modulo nao serve para esta firmware"
grep -q AIBinder_Class_define "$V3" || abort "Biblioteca de digital incompativel"
[ "$(cat /mnt/vendor/persist/fps/vendor_id)" = egis ] || abort "O sensor deste aparelho nao e Egis"
set_perm_recursive "$MODPATH" 0 0 0755 0644
