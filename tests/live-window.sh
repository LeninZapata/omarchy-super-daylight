#!/usr/bin/env bash
# Prueba en vivo de la ventana, con teclas: vista previa, cancelar, cerrar a mitad, guardar, mover, repetida,
# añadir, quitar, casilla y valores de fábrica. Cambia la pantalla y lo restaura todo. No toques el teclado.
set -uo pipefail
cd "$(dirname "$0")"
ID=leninzapata.super-daylight CONFIG=$HOME/.config/omarchy/super-daylight/settings.json
shots=${1:-}
sd() { omarchy-shell "$ID" "$@"; }
k() { ./window.sh keys "$@" || exit 1; }
bright() { omarchy-brightness-display; }
slot() { sd state | jq -c --arg t "$1" '[.slots[] | select(.time == $t) | .enabled, .brightness, .temperature]'; }
shot() { [[ -z $shots ]] || ./window.sh shot "$shots/$1.png"; }
fails=0
check() { if [[ $2 == "$3" ]]; then echo "✓ $1 ($2)"; else echo "✗ $1: salió «$2», se esperaba «$3»"; fails=$((fails + 1)); fi; }
backup=$(mktemp "$CONFIG.XXXX"); cp "$CONFIG" "$backup"; before=$(bright)
restore() { ./window.sh close; mv "$backup" "$CONFIG"; sleep 7; omarchy-brightness-display --no-osd "$before%"; echo "restaurado: $(bright)% · fallos: $fails"; }
trap restore EXIT
sd setNotify off >/dev/null; sleep 1          # Lenin puede tenerlos encendidos

now=$(date -d '-1 minute' +%H:%M) new=$(date -d '+4 minutes' +%H:%M)
sd setSlot "$now" on 28 none >/dev/null; sleep 4
./window.sh open || exit 1

k Return S-Right Down t; sleep 3                    # 28 → 38 %, y t quita «sin tinte»: 4000 K
check "vista previa en la pantalla" "$(bright) $(hyprctl hyprsunset temperature)" "38 4000"
check "la vista previa no se guarda" "$(slot "$now")" "[true,28,null]"
shot edit
k Escape; sleep 4
check "cancelar devuelve el vigente" "$(bright) $(hyprctl hyprsunset identity get)" "28 true"

sd setSlot 00:03 off 45 3000 >/dev/null; sleep 1        # apagado: también se puede ver
for _ in $(seq 30); do k Up; done                   # al interruptor; los horarios empiezan 5 más abajo
for _ in $(seq $((5 + $(sd state | jq '[.slots[].time] | index("00:03")')))); do k Down; done
k v; sleep 3
check "ver un horario" "$(bright) $(hyprctl hyprsunset temperature)" "45 3000"
check "verlo no lo cambia" "$(slot 00:03)" "[false,45,3000]"
shot view
k v; sleep 4; check "volver con la misma tecla" "$(bright) $(hyprctl hyprsunset identity get)" "28 true"
k v; sleep 2.5; b=$(bright); k Escape; sleep 4
check "volver con Esc, sin cerrar la ventana" "$b $(bright) $(sd state | jq .settingsOpen)" "45 28 true"
k v; sleep 2.5; b=$(bright); sd removeSlot 00:03 >/dev/null; sleep 4
check "quitarlo mientras se ve" "$b $(bright)" "45 28"
./window.sh close; sleep 0.5; ./window.sh open || exit 1

for _ in $(seq 30); do k Up; done; k Down Down Down Down     # la fila de la pausa
k space; sleep 4; check "pausar desde la ventana" "$(bright) $(sd state | jq .pause.minutesLeft)" "30 30"
shot paused; [[ -z $shots ]] || grim -g "1300,1040 1260x40" "$shots/bar-paused.png"
k p; sleep 4; check "terminarla" "$(bright) $(sd state | jq .pause)" "28 null"
k Return Right Down S-Right; sleep 3; check "ver la pausa al editarla" "$(bright)" "40"; shot pause-edit
press() { ydotool key -d 30 125:1 29:1 "$1:1" "$1:0" 29:0 125:0; sleep 0.8; }      # Super + Ctrl + tecla
k c; press 25; shot pause-taken                                                    # P: es de «Power»
check "atajo ocupado: se rechaza" "$(sd state | jq -r .pauseSettings.shortcut)" "SUPER + CTRL + ALT + P"
k c; press 67; k Return; sleep 4                                                   # F9
check "guardar la pausa" "$(sd state | jq -c '.pauseSettings | [.minutes, .brightness, .temperature, .shortcut]') $(bright)" '[35,40,null,"SUPER + CTRL + F9"] 28'
./window.sh close; sleep 0.5; ./window.sh open || exit 1

k Return S-Right; sleep 2.5; b=$(bright); ./window.sh close; sleep 4
check "cerrar la ventana a mitad" "$b $(bright)" "38 28"

./window.sh open || exit 1
k Return S-Right; sleep 2.5; b=$(bright); ./reload.sh >/dev/null; sleep 5
check "reiniciar el shell a mitad" "$b $(bright)" "38 28"

./window.sh open || exit 1
k Return Left Left Return; sleep 4
check "guardar" "$(slot "$now") $(bright)" "[true,26,null] 26"

k Return Up Right Return; sleep 1
check "mover la hora" "$(slot "$now")$(slot "$new")" "[][true,26,null]"
sd setSlot "$now" on 28 none >/dev/null; sleep 1
k Return Up Left Return; sleep 0.5
check "hora repetida: no se guarda" "$(slot "$new")" "[true,26,null]"
shot repeated
k Escape
n0=$(sd state | jq '.slots | length')
k n; shot new; k Return; sleep 1
check "añadir" "$(( $(sd state | jq '.slots | length') - n0 ))" 1
k Return Delete; shot delete; k Return; sleep 1
check "quitar, con confirmación" "$(( $(sd state | jq '.slots | length') - n0 ))" 0

for _ in $(seq 30); do k Up; done                   # arriba del todo: el interruptor general
k space; sleep 0.5; check "apagar todo" "$(sd state | jq .enabled)" false; shot off
k space; sleep 0.5; check "encender todo" "$(sd state | jq .enabled)" true
k Down space; sleep 0.5; check "avisos, desde la ventana" "$(sd state | jq .notify)" true; shot notify
k space; sleep 0.5; check "y quitarlos" "$(sd state | jq .notify)" false
k Down Return; shot factory; k Return; sleep 1
check "valores de fábrica" "$(sd state | jq -c '[.slots[].time] | length')" 10
k Down Down Down space; sleep 0.5
check "casilla de las 00:00" "$(slot 00:00)" "[false,15,3300]"
exit $fails
