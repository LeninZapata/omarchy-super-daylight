#!/usr/bin/env bash
# La consulta de atajos (bin/read-binds, BindsProbe.qml) con un hyprctl de mentira que se cuelga, no acaba nunca o
# contesta basura. Invisible y sin tocar Hyprland ni los ajustes: se puede pasar mientras alguien trabaja.
set -uo pipefail
plugin=$(realpath "$(dirname "$0")/..") work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/bin" "$work/config"
cat > "$work/bin/hyprctl" <<SH
#!/bin/bash
echo x >> "$work/calls"
case \$(cat "$work/mode") in
  hang) trap '' TERM; while :; do sleep 0.2; done ;;
  endless) exec yes '[{"key":"P"},' ;;
  bad) echo 'not json' ;;
  good) echo '[{"modmask":64,"key":"P","description":"Other"}]' ;;
esac
SH
chmod +x "$work/bin/hyprctl"
export PATH="$work/bin:$PATH"
fails=0
check() { if [[ $2 == "$3" ]]; then echo "ok    $1"; else echo "FALLO $1: «$2», se esperaba «$3»"; fails=$((fails + 1)); fi; }
read_binds() { echo "$1" > "$work/mode"; SECONDS=0; timeout 20 "$plugin/bin/read-binds" > "$work/out"; }

read_binds hang
check "colgado y sordo a TERM: se corta" "$(( SECONDS <= 9 )) $(stat -c %s "$work/out")" "1 0"
check "y no deja el proceso vivo" "$(pgrep -fc "$work/bin/hyprctl")" 0
read_binds endless
check "respuesta sin fin: se corta en 1 MB" "$(( SECONDS <= 9 )) $(stat -c %s "$work/out")" "1 1048576"
read_binds good
check "respuesta buena: entera" "$(jq -r '.[0].key' "$work/out")" P

cp "$plugin/BindsProbe.qml" "$plugin/Binds.js" "$work/config/"
cat > "$work/config/shell.qml" <<QML
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
  id: root
  property int phase: 0
  property int missed: 0
  function mode(name) { modeFile.setText(name + "\n") }
  FileView { id: modeFile; path: "$work/mode"; atomicWrites: true; blockWrites: true }
  BindsProbe {
    id: probe
    script: "$plugin/bin/read-binds"
    delays: [100, 150, 200, 250]
    onMissed: { root.missed++; if (root.phase === 2 && root.missed === 2) root.mode("good") }
    onGaveUp: { console.log("FIN rendido " + root.missed); rest.start() }
    onAnswered: taken => { console.log("FIN respuesta " + root.missed + " " + JSON.stringify(taken)); if (root.phase === 2) Qt.quit() }
  }
  // Tras rendirse se espera un buen rato: no debe lanzar nada más. Luego, otra vez desde cero.
  Timer { id: rest; interval: 2000; onTriggered: { console.log("FIN quieto " + root.missed); root.phase = 2; root.missed = 0; probe.start() } }
  Component.onCompleted: { mode("bad"); root.phase = 1; probe.start(); probe.start() }
}
QML
: > "$work/calls"
QT_QPA_PLATFORM=offscreen timeout 40 quickshell -p "$work/config" --no-color >"$work/log" 2>&1 </dev/null
out=$(sed -nE 's/^.*qml: FIN //p' "$work/log")
check "basura: 5 intentos y se rinde" "$(sed -n 1p <<<"$out")" "rendido 5"
check "rendido: no lanza nada más" "$(sed -n 2p <<<"$out")" "quieto 5"
check "al volver a pedirlo se recupera" "$(sed -n 3p <<<"$out")" 'respuesta 2 {"SUPER + P":true}'
check "procesos lanzados en total" "$(wc -l < "$work/calls")" 8
grep -E "WARN|ERROR" "$work/log" | grep -E "BindsProbe|shell.qml"
[[ $fails == 0 ]] || { tail -15 "$work/log"; exit 1; }
