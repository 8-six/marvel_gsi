#!/system/bin/sh
# Fora da stock, o driver da Qualcomm le milos_mot_cam_cts.xml, que so tem duas cameras.
# A troca faz GetDevicesSettings ignorar isRunningWithVendorEnhancedFramework (cbnz vira b).
# Definir ro.vendor.qti.va_aosp.support teria o mesmo efeito, mas GPS, Bluetooth e rede tambem a leem.
D=${0%/*}; L=$D/log.txt; F=/vendor/lib64/hw/com.qti.chi.override.so
C=/mnt/phh/_vendor_lib64_hw_com.qti.chi.override.so # copia que o rw-system.sh da ROM ja monta sobre $F
say() { echo "$(date '+%F %T') $*" >> "$L"; }
: > "$L"
[ -f "$C" ] || { say "copia da ROM ausente (stock?): inativo"; exit 0; }
case "$(sha256sum < "$C")" in
  c9139ffe6985715efe311aa48cea957fe5413c70aba4e5fc7d9aa0978b1a33ca*) ;;
  *) say "driver de outra firmware: inativo"; exit 0 ;;
esac
printf '\337\377\377\027' | dd of="$C" bs=1 seek=3585572 conv=notrunc 2>/dev/null
cmp -s "$C" "$F" && say "ativo" || say "a ROM nao montou a copia: sem efeito"
# O build.prop do vendor aponta para media_profiles_vendor.xml, que nao existe: video so ate 352x288.
P=/vendor/etc/media_profiles_volcano_v1.xml
[ -e "$(getprop media.settings.xml)" ] || { [ -f $P ] && resetprop media.settings.xml $P; }
say "perfis de video: $(getprop media.settings.xml)"
