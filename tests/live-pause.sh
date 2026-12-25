#!/usr/bin/env bash
# Prueba en vivo de la pausa y su atajo (~4 min). Cambia la pantalla y lo restaura todo. No toques el teclado.
set -uo pipefail
cd "$(dirname "$0")"
ID=leninzapata.super-daylight CONFIG=$HOME/.config/omarchy/super-daylight/settings.json
sd() { omarchy-shell "$ID" "$@"; }
bright() { omarchy-brightness-display; }
paused() { sd state | jq -r 'if .pause then "pausa" else "no" end'; }
ours() { hyprctl binds -j | jq -c '[.[] | select(.description == "Super Daylight: pause") | [.modmask, .key]]'; }
# ydotool, no wtype: su teclado virtual no dispara los atajos de Hyprland. 125 Super · 29 Ctrl · 56 Alt · 25 P
press() { ydotool key -d 30 125:1 29:1 56:1 25:1 25:0 56:0 29:0 125:0; }
fails=0
check() { if [[ $2 == "$3" ]]; then echo "✓ $1 ($2)"; else echo "✗ $1: salió «$2», se esperaba «$3»"; fails=$((fails + 1)); fi; }
backup=$(mktemp "$CONFIG.XXXX"); cp "$CONFIG" "$backup"; before=$(bright)
restore() { sd endPause >/dev/null; mv "$backup" "$CONFIG"; sleep 7; omarchy-brightness-display --no-osd "$before%"; echo "restaurado: $(bright)% · fallos: $fails"; }
trap restore EXIT

at() { date -d "$1" +%H:%M; }
sd setSlot "$(at '-1 minute')" on 22 4000 >/dev/null; sleep 4
check "de partida, el horario" "$(bright) $(hyprctl hyprsunset temperature)" "22 4000"
check "atajo puesto una vez" "$(ours)" '[[76,"P"]]'

press; sleep 4
check "el atajo pausa" "$(paused) $(bright) $(hyprctl hyprsunset identity get)" "pausa 30 true"
press; sleep 4
check "el atajo la termina" "$(paused) $(bright) $(hyprctl hyprsunset temperature)" "no 22 4000"

# Pausa que cruza un horario: empieza al principio de un minuto para que quepan los dos.
sleep $((60 - 10#$(date +%S)))
sd setSlot "$(at '+1 minute')" on 26 3500 >/dev/null
sd startPause 2 >/dev/null; sleep 4
omarchy-brightness-display --no-osd 40%; sleep 8
check "un cambio a mano en pausa se respeta" "$(paused) $(bright)" "pausa 40"
./reload.sh >/dev/null; sleep 4
check "reiniciar el shell no la corta" "$(paused) $(bright)" "pausa 40"
check "el atajo sigue puesto una vez" "$(ours)" '[[76,"P"]]'
sleep 50
check "llega el horario y espera" "$(paused) $(bright)" "pausa 40"
for _ in $(seq 60); do [[ $(paused) == no ]] && break; sleep 1; done; sleep 4
check "al terminar, el horario nuevo" "$(paused) $(bright) $(hyprctl hyprsunset temperature)" "no 26 3500"

sd startPause 5 >/dev/null; sleep 4; b=$(bright)
sd setEnabled off >/dev/null; sleep 1
check "apagar el plugin la termina sin tocar la pantalla" "$b $(paused) $(bright)" "30 no 30"
press; sleep 1; check "apagado, el atajo no pausa" "$(paused)" "no"
sd setEnabled on >/dev/null; sleep 4; check "encender aplica el horario" "$(bright)" "26"

hyprctl reload >/dev/null; sleep 3
check "tras recargar Hyprland" "$(ours)" '[[76,"P"]]'
edit() { jq "$1" "$CONFIG" > "$CONFIG.tmp" && mv "$CONFIG.tmp" "$CONFIG"; sleep 2; }
others() { hyprctl binds -j | jq -c '[.[] | select(.modmask == 68 and (.key | ascii_upcase) == "P") | .description]'; }
o=$(others)
edit '.pause.shortcut = "SUPER + CTRL + P"'
check "ocupado por otro: no se pisa" "$(sd state | jq -r .shortcutProblem) $(ours) $(others)" "taken [] $o"
edit '.pause.shortcut = "SUPER + CTRL + ALT + F9"'
check "cambiar el atajo" "$(ours)" '[[76,"F9"]]'
exit $fails
