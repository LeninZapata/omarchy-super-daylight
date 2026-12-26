#!/usr/bin/env bash
# Prueba en vivo de las reglas (DATOS.md): consola, archivo roto, cambio a mano, reinicio del shell,
# sesión nueva, apagar/encender, fallo del monitor y sin tinte. Cambia la pantalla, reinicia el shell
# dos veces y lo deja todo como estaba.
set -uo pipefail
cd "$(dirname "$0")"
ID=leninzapata.super-daylight
CONFIG=$HOME/.config/omarchy/super-daylight/settings.json
STATE=$XDG_RUNTIME_DIR/omarchy-super-daylight/state.json
sd() { omarchy-shell "$ID" "$@"; }
bright() { omarchy-brightness-display; }
hand() { omarchy-brightness-display --no-osd "$1%"; }
fails=0
check() { if [[ $2 == "$3" ]]; then echo "✓ $1 ($2)"; else echo "✗ $1: salió «$2», se esperaba «$3»"; fails=$((fails + 1)); fi; }

backup=$(mktemp "$CONFIG.XXXX"); cp "$CONFIG" "$backup"
before=$(bright)
restore() { mv "$backup" "$CONFIG"; sleep 7; hand "$before"; echo "restaurado: $(bright)% · fallos: $fails"; }
trap restore EXIT

# Un horario que empezó hace un minuto: es el vigente durante toda la prueba.
now=$(date -d '-1 minute' +%H:%M)
sd setSlot "$now" on 24 4200 >/dev/null; sleep 5
check "setSlot aplica al momento: brillo" "$(bright)" 24
check "setSlot aplica al momento: temperatura" "$(hyprctl hyprsunset temperature)" 4200
check "valor inválido rechazado" "$(sd setSlot "$now" on 0 4200)" "error: $now: brightness must be 1-100"
check "quitar una hora que no existe" "$(sd removeSlot 04:44)" "error: no slot at 04:44"

good=$(mktemp); cp "$CONFIG" "$good"
echo '{ roto' >"$CONFIG"; sum=$(sha1sum <"$CONFIG"); hand 33; sleep 7
check "archivo roto: la pantalla no se toca" "$(bright)" 33
check "archivo roto: no se sobrescribe" "$(sd setEnabled off | cut -c1-28) $([[ $(sha1sum <"$CONFIG") == "$sum" ]] && echo igual)" "error: settings not loaded:  igual"
mv "$good" "$CONFIG"; sleep 6

hand 40; hyprctl hyprsunset temperature 5200 >/dev/null; sleep 65
check "cambio a mano respetado al minuto: brillo" "$(bright)" 40
check "cambio a mano respetado al minuto: temperatura" "$(hyprctl hyprsunset temperature)" 5200
./reload.sh >/dev/null; sleep 8
check "cambio a mano respetado al reiniciar el shell" "$(bright)" 40

jq -c '.session = "otra"' "$STATE" >"$STATE.new" && mv "$STATE.new" "$STATE"
./reload.sh >/dev/null; sleep 8
check "sesión nueva: aplica el vigente" "$(bright) $(hyprctl hyprsunset temperature)" "24 4200"

sd setEnabled off >/dev/null; sleep 6
check "apagar: pantalla normal" "$(bright) $(hyprctl hyprsunset identity get)" "$(sd state | jq .pauseSettings.brightness) true"
hand 41; hyprctl hyprsunset temperature 5200 >/dev/null; sleep 7
check "apagado: después no se toca" "$(bright) $(hyprctl hyprsunset temperature)" "41 5200"
./reload.sh >/dev/null; sleep 7
check "apagado, tras reiniciar el shell tampoco" "$(bright)" 41
sd setEnabled on >/dev/null; sleep 6
check "encendido: aplica el vigente" "$(bright)" 24

# El candado de Omarchy tomado: su orden sale con 0 sin hacer nada.
( flock 9; sleep 12 ) 9>"$XDG_RUNTIME_DIR/omarchy-brightness-display.lock" &
sleep 1; sd setSlot "$now" on 27 none >/dev/null; sleep 5
check "monitor ocupado: brillo pendiente" "$(bright) $(sd state | jq -c '.pending.brightness')" '24 ["HDMI-A-1"]'
check "sin tinte, aunque el brillo falle" "$(hyprctl hyprsunset identity get)" true
wait; sleep 9
check "al liberarse, entra solo" "$(bright) $(sd state | jq -c '.pending.brightness')" "27 []"
sd removeSlot "$now" >/dev/null
exit $fails
