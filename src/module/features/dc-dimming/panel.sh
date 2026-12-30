PANEL_STATE=/sys/class/drm/card0-DSI-1/panelDC
PANEL_SERVICE=com.motorola.hardware.display.panel.IDisplayPanel/default
SET_DC_MODE=4 # Number of setDcMode in the service

set_dc() {
  [ "$(cat "$PANEL_STATE")" = "$1" ] || service call "$PANEL_SERVICE" $SET_DC_MODE i32 "$1" > /dev/null
  [ "$(cat "$PANEL_STATE")" = "$1" ]
}
