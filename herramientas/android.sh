#!/usr/bin/env bash
# Funciones para grabar tomas de una app Android en el EMULADOR.
# Uso, desde el grabar.sh de una app:   source "$(dirname "$0")/../../herramientas/android.sh"
#
# Nunca graba en un teléfono físico: ANDROID_SERIAL tiene que ser un emulador.

: "${ANDROID_SERIAL:=emulator-5554}"
export ANDROID_SERIAL
case "$ANDROID_SERIAL" in
  emulator-*) ;;
  *) echo "ANDROID_SERIAL=$ANDROID_SERIAL no es un emulador; las tomas solo se graban en emulador." >&2; exit 1 ;;
esac
ADB="${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}"
adb() { "$ADB" "$@"; }

_UI="$(mktemp -t promo-ui).xml"
read -r PANTALLA_W PANTALLA_H < <(adb shell wm size | awk -F'[ x]' '/Physical/ {print $3, $4}')

# --- Interfaz (uiautomator) ---------------------------------------------------

ui_volcar() { adb shell uiautomator dump /sdcard/promo-ui.xml >/dev/null 2>&1; adb pull /sdcard/promo-ui.xml "$_UI" >/dev/null 2>&1; }

# Centro "x y" del n-ésimo nodo (por omisión el 1.º) que contiene el patrón, p. ej. ui_centro 'text="Pagos"'.
ui_centro() {
  ui_volcar
  grep -o "<node [^>]*$1[^>]*>" "$_UI" | sed -n "${2:-1}p" | grep -o 'bounds="[^"]*"' \
    | awk -F'[][,"]' '{print int(($3+$6)/2), int(($4+$7)/2)}'
}

# Toca el nodo; falla si no está en pantalla.
ui_tocar() {
  local p; p="$(ui_centro "$1" "${2:-1}")"
  [ -n "$p" ] || { echo "No está en pantalla: $1" >&2; return 1; }
  # shellcheck disable=SC2086
  adb shell input tap $p
}

# Espera hasta 10 s a que el patrón aparezca en pantalla.
ui_esperar() {
  for _ in $(seq 1 20); do ui_volcar; grep -q "$1" "$_UI" && return 0; sleep 0.5; done
  echo "No apareció: $1" >&2; return 1
}

tocar() { adb shell input tap "$1" "$2"; }

# Desliza en vertical entre dos alturas en fracción de pantalla (0 = arriba): deslizar 0.77 0.43 2500
deslizar() {
  local x=$((PANTALLA_W / 2))
  local y1; y1=$(awk -v f="$1" -v h="$PANTALLA_H" 'BEGIN {print int(f * h)}')
  local y2; y2=$(awk -v f="$2" -v h="$PANTALLA_H" 'BEGIN {print int(f * h)}')
  adb shell input swipe "$x" "$y1" "$x" "$y2" "${3:-900}"
}

# --- Pantalla limpia ------------------------------------------------------------

# Barra de estado de demostración: 9:41, batería llena, señal completa, sin notificaciones.
modo_demo() {
  adb shell settings put global sysui_demo_allowed 1
  local c
  for c in "enter" "clock -e hhmm 0941" "battery -e level 100 -e plugged false" \
           "network -e wifi show -e level 4 -e mobile show -e datatype none -e level 4" "notifications -e visible false"; do
    # shellcheck disable=SC2086
    adb shell am broadcast -a com.android.systemui.demo -e command $c >/dev/null
  done
}
salir_modo_demo() { adb shell am broadcast -a com.android.systemui.demo -e command exit >/dev/null; }

toques() { adb shell settings put system show_touches "$([ "$1" = si ] && echo 1 || echo 0)"; }

# --- Grabación ------------------------------------------------------------------

# Ancho 1080 y alto proporcional múltiplo de 16 (el códec del emulador no acepta la resolución nativa).
_GRABAR_H=$(awk -v w="$PANTALLA_W" -v h="$PANTALLA_H" 'BEGIN {print int(1080 * h / w / 16 + 0.5) * 16}')

grabar_inicio() {
  adb shell rm -f /sdcard/promo-toma.mp4
  adb shell screenrecord --size "1080x$_GRABAR_H" --bit-rate 16000000 /sdcard/promo-toma.mp4 &
  sleep 1.5
}

# Termina la toma y la guarda como $TOMAS/<nombre>.mp4. Con la pantalla quieta screenrecord no graba cuadros:
# cada toma necesita algo de movimiento.
grabar_fin() {
  sleep 1
  adb shell pkill -INT screenrecord
  sleep 2
  adb pull /sdcard/promo-toma.mp4 "$TOMAS/$1.mp4" >/dev/null && echo "toma: $1.mp4"
}

captura() { adb exec-out screencap -p >"$TOMAS/$1.png" && echo "captura: $1.png"; }

limpiar_emulador() {
  salir_modo_demo
  toques no
  adb shell rm -f /sdcard/promo-toma.mp4 /sdcard/promo-ui.xml
  rm -f "$_UI"
}
