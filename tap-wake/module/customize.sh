[ "$ARCH" = arm64 ] || abort "! Somente arm64"
[ -e /sys/class/touchscreen/primary/gesture ] || abort "! Painel sem controle de gestos: aparelho errado"
[ "$(getprop ro.product.vendor.device)" = marvel ] || ui_print "- Aviso: aparelho '$(getprop ro.product.vendor.device)' diferente de marvel"
set_perm "$MODPATH/tapwake" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
