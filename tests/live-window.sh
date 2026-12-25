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

now=$(date -d '-1 minute' +%H:%M) new=$(date -d '+4 minutes' +%H:%M)
sd setSlot "$now" on 28 none >/dev/null; sleep 4
./window.sh open || exit 1

k Return S-Right Down t; sleep 3                    # 28 → 38 %, y t quita «sin tinte»: 4000 K
check "vista previa en la pantalla" "$(bright) $(hyprctl hyprsunset temperature)" "38 4000"
check "la vista previa no se guarda" "$(slot "$now")" "[true,28,null]"
shot edit
k Escape; sleep 4
check "cancelar devuelve el vigente" "$(bright) $(hyprctl hyprsunset identity get)" "28 true"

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
k Down Return; shot factory; k Return; sleep 1
check "valores de fábrica" "$(sd state | jq -c '[.slots[].time] | length')" 10
k Down Down space; sleep 0.5
check "casilla de las 00:00" "$(slot 00:00)" "[false,1,2500]"
exit $fails
