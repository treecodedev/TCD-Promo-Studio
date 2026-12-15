#!/usr/bin/env bash
# Graba en el emulador las tomas del guion promo-29s de Kensho, con el build mock (datos ficticios, sin red).
#
#   apps/kensho/grabar.sh                 # escenario default
#   ESCENARIO=pastDue apps/kensho/grabar.sh
#
# Necesita el repositorio de Kensho (KENSHO_REPO) y el emulador encendido (ANDROID_SERIAL, por omisión emulator-5554).
set -euo pipefail
cd "$(dirname "$0")"
source ../../herramientas/android.sh

KENSHO_REPO="${KENSHO_REPO:-$HOME/Repository/iLara/GooglePlayStore/TreeCodeDev/kensho}"
PAQUETE=dev.treecode.kensho.mock
TOMAS="$PWD/tomas"
mkdir -p "$TOMAS"
trap limpiar_emulador EXIT

echo "Instalando Kensho Mock (${ESCENARIO:-default})…"
(cd "$KENSHO_REPO" && ./gradlew -q :app:installMock -Pkensho.mockScenario="${ESCENARIO:-default}" 2>&1 | grep -v '^w:' || true)
adb shell pm clear "$PAQUETE" >/dev/null
adb shell pm grant "$PAQUETE" android.permission.POST_NOTIFICATIONS
# Inicia sesión con el mismo paso que usan las capturas del repositorio de Kensho.
(cd "$KENSHO_REPO" && python3 -B -c '
import importlib.util
spec = importlib.util.spec_from_file_location("cap", "scripts/mock/capturas.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
m.cat.elegir_emulador(); m.iniciar_sesion()')
modo_demo
ui_esperar 'text="Resumen"'

# 01 · Resumen del dojo
toques no
grabar_inicio; sleep 2.5; deslizar 0.63 0.50 1500; sleep 2; grabar_fin 01-resumen
deslizar 0.37 0.70 400

# 02 · Pase de lista: marcar a los dos alumnos que faltan (coordenadas antes de grabar, para no dejar pausas)
ui_tocar 'text="Registro"'; ui_esperar 'Marcar a todos'
LIAM=$(ui_centro 'text="REGISTRAR"' 1)
deslizar 0.77 0.60 700; sleep 1
SARAH=$(ui_centro 'text="REGISTRAR"' 2)
deslizar 0.50 0.73 500; sleep 1
toques si
grabar_inicio; sleep 1.5
tocar ${LIAM}; sleep 1.8; deslizar 0.77 0.60 700; sleep 0.8; tocar ${SARAH}; sleep 2.5
grabar_fin 02-pase-de-lista

# 03 · Pagos
toques no
ui_tocar 'text="Pagos"'; ui_esperar 'Transacciones'
grabar_inicio; sleep 1.5; deslizar 0.77 0.43 2500; sleep 0.6; deslizar 0.77 0.50 2000; sleep 2; grabar_fin 03-pagos

# 04 · Cobro a Sarah: Cobrar → Efectivo → Confirmar
deslizar 0.735 0.535 800; sleep 1
ui_volcar
SARAH_Y=$(grep -o '<node [^>]*text="Sarah Jenkins"[^>]*>' "$_UI" | grep -o 'bounds="[^"]*"' | awk -F'[][,"]' '{print $4; exit}')
COBRAR=$(grep -o '<node [^>]*text="Cobrar"[^>]*>' "$_UI" | grep -o 'bounds="[^"]*"' \
  | awk -F'[][,"]' -v y="$SARAH_Y" '$4 > y {print int(($3+$6)/2), int(($4+$7)/2); exit}')
tocar ${COBRAR}; ui_esperar 'CONCEPTO A LIQUIDAR'
EFECTIVO=$(ui_centro 'text="Efectivo"')
tocar ${EFECTIVO}; sleep 1; deslizar 0.80 0.40 600; sleep 1
CONFIRMAR=$(ui_centro 'text="Confirmar cobro')
adb shell input keyevent BACK; sleep 1.5
toques si
grabar_inicio; sleep 1.5
tocar ${COBRAR}; sleep 2.2; tocar ${EFECTIVO}; sleep 1.2; deslizar 0.80 0.40 600; sleep 0.8; tocar ${CONFIRMAR}; sleep 3.5
grabar_fin 04-cobro

# 05 · La lista con el cargo de Sarah ya pagado
toques no
adb shell input keyevent BACK; sleep 2
grabar_inicio; sleep 1; deslizar 0.77 0.57 1800; sleep 0.5; deslizar 0.77 0.57 1800; sleep 2; grabar_fin 05-pagos-pagado

# 06 · Perfil de Kenji: rango y asistencia
ui_tocar 'text="Estudiantes"'; sleep 2
KENJI=$(ui_centro 'text="Kenji Sato"')
grabar_inicio; sleep 1.2; tocar ${KENJI}; sleep 3.5; deslizar 0.77 0.50 1800; sleep 3; grabar_fin 06-perfil-kenji

# 07–10 · Capturas fijas para los mockups
deslizar 0.40 0.87 300; sleep 1.5; captura 07-perfil
adb shell input keyevent BACK; sleep 1.5
ui_tocar 'text="Resumen"'; sleep 2.5; captura 08-resumen
ui_tocar 'text="Registro"'; sleep 2.5; captura 09-pase-de-lista
ui_tocar 'text="Pagos"'; sleep 2.5; captura 10-pagos

echo "Tomas en $TOMAS. Revisa los segundos 'desde' del guion si cambió el ritmo."
