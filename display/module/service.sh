#!/system/bin/sh
D=${0%/*}
# Margens da barra de status da stock, em px. Nao trocar por APK montado: o Zygisk Next
# desfaz a montagem dentro do SystemUI, que entao quebra sem parar ao ler o recurso.
# Altura: 144px - (2*31px + 62px dos icones) = 20px no topo.
# O Android descarta estes overlays a cada boot, e o SystemUI so le as margens ao iniciar.
T=$(CLASSPATH=$D/bar.jar app_process / Bar MarvelBarSide rounded_corner_content_padding 45 \
  MarvelBarBottom status_bar_bottom_aligned_margin_rotation_0 31 2>/dev/null)
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 1; done
P=$(pidof com.android.systemui)
if [ -z "$T" ]; then R=falhou
elif [ "$(awk '{print $22}' "/proc/$P/stat")" -gt "$T" ]; then R=ativas
else kill "$P"; R="ativas, SystemUI reiniciado"; fi # chegou tarde
echo "$(date '+%F %T') margens da barra: $R ($T)" >> "$D/log.txt"
sleep 20
rm -f "$D/tries"
cmd overlay list --user 0 | grep -qF '[x] com.marvel.display.overlay' && R=ativo || R="overlay nao aplicado"
echo "$(date '+%F %T') $R" >> "$D/log.txt"
