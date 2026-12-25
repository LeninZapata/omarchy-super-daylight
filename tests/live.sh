#!/usr/bin/env bash
# Prueba en vivo de punta a punta: crea un horario a 2 minutos vista (22 %, 4000 K), espera a que llegue
# solo, lee el monitor y hyprsunset, y deja la lista y el brillo como estaban. Cambia la pantalla.
set -euo pipefail
ID=leninzapata.super-daylight
CONFIG=$HOME/.config/omarchy/super-daylight/settings.json
sd() { omarchy-shell "$ID" "$@"; }
backup=$(mktemp); cp "$CONFIG" "$backup"
before=$(omarchy-brightness-display)
restore() { cat "$backup" >"$CONFIG"; rm -f "$backup"; sleep 7; omarchy-brightness-display --no-osd "$before%"; echo "restaurado: $(omarchy-brightness-display)%"; }
trap restore EXIT

at=$(date -d '+2 minutes' +%H:%M)
echo "antes: $before% · horario de prueba a las $at"
sd setSlot "$at" on 22 4000
while [[ $(date +%H:%M) != "$at" ]]; do sleep 1; done
for _ in $(seq 30); do
  sleep 1
  b=$(ddcutil getvcp 10 --brief | awk '{print $4}') t=$(hyprctl hyprsunset temperature 2>/dev/null || true)
  [[ $b == 22 && $t == 4000 ]] && break
done
echo "$(date +%T) DDC: $b · hyprsunset: $t"
[[ $b == 22 && $t == 4000 ]] && echo "OK" || { echo "FALLO"; sd state; exit 1; }
