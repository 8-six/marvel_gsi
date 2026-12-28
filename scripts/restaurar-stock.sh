#!/usr/bin/env bash
# Regrava a firmware 36-31-2 no slot _a e apaga os dados.
# Uso: restaurar-stock.sh <pasta da firmware extraída> [conferir]
# Fora da sequência da Motorola: gpt.bin, bootloader.img e "oem config unset".
. "$(dirname "$0")/comum.sh"
cd "${1:?informe a pasta da firmware extraída}"
grep -q 'A171SWEH.36-31-2 ' flashfile.xml && grep -q 'phone_model model="marvel_g"' flashfile.xml || parar "firmware diferente da 36-31-2 marvel_g"
echo "Conferindo a firmware..."
L=$(grep -oE 'MD5="[0-9a-f]{32}" filename="[^"]+" operation="flash"' flashfile.xml | sed -E 's/MD5="([0-9a-f]+)" filename="([^"]+)".*/\1  \2/')
[ "$(wc -l <<<"$L")" = 40 ] || parar "lista de arquivos incompleta"
md5sum -c --quiet - <<<"$L" || parar "arquivo da firmware corrompido"
echo "Firmware íntegra."
[ "${2:-}" = conferir ] && exit 0
confirmar APAGAR
ir_ao_bootloader
fb oem fb_mode_set
for x in vbmeta:vbmeta.img vbmeta_system:vbmeta_system.img radio:radio.img bluetooth:BTFM.bin dsp:dspso.bin \
  logo:logo.bin boot:boot.img init_boot:init_boot.img vendor_boot:vendor_boot.img dtbo:dtbo.img recovery:recovery.img pvmfw:pvmfw.img; do
  fb flash "${x%%:*}" "${x#*:}"
done
for i in $(seq 0 25); do echo "super $((i+1))/26"; fb flash super "super.img_sparsechunk.$i"; done
for p in apdp apdpb debug_token carrier userdata metadata ddr; do fb erase "$p"; done
fb oem fb_mode_clear
fb reboot
echo "CONCLUÍDO. O primeiro início demora alguns minutos."
