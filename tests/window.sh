#!/usr/bin/env bash
# Ayudas para probar la ventana en vivo. Uso:
#   tests/window.sh open | close | shot <salida.png> | keys <Tecla>...   (nombres de wtype: Down, Return, n, S-Right…)
# `keys` comprueba antes de CADA tecla que la ventana tiene el foco: nunca escribe en otra.
set -euo pipefail
ID=leninzapata.super-daylight TITLE="Super Daylight"
focused() { [[ $(hyprctl activewindow -j | jq -r '.title // ""') == "$TITLE" ]]; }
case $1 in
  open) omarchy-shell "$ID" openSettings >/dev/null; for _ in $(seq 20); do sleep 0.2; focused && { sleep 0.4; exit 0; }; done; echo "la ventana no tomó el foco"; exit 1 ;;
  close) omarchy-shell "$ID" closeSettings >/dev/null ;;
  shot) geom=$(hyprctl clients -j | jq -r --arg t "$TITLE" '.[] | select(.title == $t) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
        [[ -n $geom ]] || { echo "no hay ventana"; exit 2; }; grim -g "$geom" "$2" ;;
  keys) shift; for k in "$@"; do focused || { echo "sin foco: no se envía $k"; exit 1; }
          if [[ $k == S-* ]]; then wtype -M shift -k "${k#S-}" -m shift; else wtype -k "$k"; fi; sleep 0.12; done ;;
esac
