#!/usr/bin/env bash
# Prueba en vivo con alguien mirando: ① llega un horario tenue y cálido y se ve 15 s; ② con la pantalla
# apagada llega otro, queda pendiente, y se aplica al encenderla. Lo restaura todo al final.
set -uo pipefail
ID=leninzapata.super-daylight
CONFIG=$HOME/.config/omarchy/super-daylight/settings.json
sd() { omarchy-shell "$ID" "$@"; }
now() { echo "$(omarchy-brightness-display) $(hyprctl hyprsunset temperature)"; }
pending() { sd state | jq -c '[.current.brightness, .pending.brightness, .errors.brightness]'; }
until_minute() { while [[ $(date +%H:%M) < "$1" ]]; do sleep 0.5; done; }
backup=$(mktemp "$CONFIG.XXXX"); cp "$CONFIG" "$backup"; before=$(omarchy-brightness-display)
restore() {
  omarchy-brightness-display on; mv "$backup" "$CONFIG"; sleep 8
  omarchy-brightness-display --no-osd "$before%"; echo "restaurado: $(omarchy-brightness-display)% · sin tinte: $(hyprctl hyprsunset identity get)"
}
trap restore EXIT

a=$(date -d '+1 minute' +%H:%M)
(( 10#$(date +%S) > 50 )) && a=$(date -d '+2 minutes' +%H:%M)
sd setSlot "$a" on 8 3000 >/dev/null; until_minute "$a"; sleep 7
echo "① $(date +%T) brillo y temperatura: $(now) (se espera 8 3000)"
sleep 15

b=$(date -d '+1 minute' +%H:%M)
(( 10#$(date +%S) > 45 )) && b=$(date -d '+2 minutes' +%H:%M)
sd setSlot "$b" on 26 4500 >/dev/null
while (( $(date -d "$b" +%s) - $(date +%s) > 10 )); do sleep 0.5; done
omarchy-brightness-display off; echo "② $(date +%T) pantalla apagada"
until_minute "$b"; sleep 12
echo "   $(date +%T) encendida: $(hyprctl monitors -j | jq -c '[.[] | [.name, .dpmsStatus]]') · con ella apagada: $(pending)"
omarchy-brightness-display on; echo "   $(date +%T) se enciende"
for _ in $(seq 40); do sleep 1; [[ $(now) == "26 4500" ]] && break; done
echo "   $(date +%T) brillo y temperatura: $(now) (se espera 26 4500) · $(pending)"
sleep 5
