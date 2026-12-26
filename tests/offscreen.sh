#!/usr/bin/env bash
# Prueba la ventana SIN enseñarla: otra copia de quickshell, invisible, con un servicio de mentira. No toma el
# foco, no toca la pantalla ni los ajustes: es la que se puede pasar mientras Lenin trabaja.
# Comprueba que, al editar cualquier fila, sus controles quedan enteros a la vista (a varias alturas de ventana).
# Uso: tests/offscreen.sh [captura.png]   (la captura: la última fila en edición)
set -uo pipefail
plugin=$(realpath "$(dirname "$0")/..") work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/config"
for item in "$OMARCHY_PATH"/shell/*; do [[ $(basename "$item") == shell.qml ]] || ln -s "$item" "$work/config/"; done
cp "$plugin/Settings.js" "$work/config/"
cat > "$work/config/shell.qml" <<QML
import QtQuick
import Quickshell
import qs.Commons
import "Settings.js" as Settings

ShellRoot {
  id: root
  property var win: null
  property var list: null
  property int at: -1
  property int step: 0
  property int rest: 0
  property int fails: 0
  // Alto de la ventana, cuántos horarios, el que se edita y dónde estaba la lista antes: arriba o abajo del todo.
  property var cases: {
    var out = [], ten = Settings.defaults().slots, full = []
    for (var h = 0; h < 24; h++) full.push({ time: Settings.shiftTime("00:00", h * 60), enabled: true, brightness: 30, temperature: null })
    ;[[800, full], [480, ten], [800, ten]].forEach(function(g) {
      g[1].forEach(function(s, i) { if (g[1] === ten || i % 4 === 3) out.push([g[0], g[1], s.time, 1], [g[0], g[1], s.time, 0]) })
      out.push([g[0], g[1], "", 1], [g[0], g[1], "", 0], [g[0], g[1], "", 1])
    })
    out.push([800, ten, "23:00", 0])     // la de la captura
    return out
  }

  Translations { id: strings; directory: "file://$plugin/i18n" }
  QtObject {
    id: fake
    property var settings: Settings.defaults()
    property var current: ({ slot: settings.slots[2] })
    property bool canPreview: true
    property var pauseUntil: null
    property string settingsError: ""
    property string shortcutProblem: ""
    property int pauseLeft: 0
    property string pauseEnd: ""
    property var takenChords: []
    function showPreview(b, t) {}
    function endPreview() {}
    function readBinds() {}
    function closeSettings() {}
    // Como el de verdad: ajustes nuevos, así que la lista se vuelve a crear.
    function saveSlot(time, draft) { settings = JSON.parse(JSON.stringify(settings)); return "" }
  }

  function find(item, test) {
    if (test(item)) return item
    for (var i = 0; i < item.children.length; i++) { var hit = find(item.children[i], test); if (hit) return hit }
    return null
  }
  function judge(what, key) {
    var card = find(list.contentItem, function(i) { return i[key] === true })
    var c = cases[at], why = ""
    if (!card) why = "no hay ninguna"
    else {
      var top = card.mapToItem(list, 0, 0).y, bottom = top + card.height
      if (top < -0.5 || bottom > list.height + 0.5) why = "va de " + Math.round(top) + " a " + Math.round(bottom) + " y se ven " + Math.round(list.height)
    }
    if (!why) return
    fails++
    console.log("FALLO " + what + " · alto " + c[0] + ", " + c[1].length + " horarios, " + (c[2] || "nuevo") + ", lista " + (c[3] ? "abajo" : "arriba") + ": " + why)
  }
  function build(height) {
    var component = Qt.createComponent("file://$plugin/SettingsWindow.qml")
    if (component.status !== Component.Ready) { console.log("FALLO " + component.errorString()); Qt.quit(); return }
    if (win) win.destroy()
    win = component.createObject(root, { service: fake, strings: strings, implicitWidth: 900, implicitHeight: height, visible: true })
    list = find(win.contentItem, function(i) { return i.contentY !== undefined && i.flickableDirection !== undefined })
  }

  // Cuatro pasos por caso: preparar, abrir, mirar el editor (y guardar), mirar que la fila sigue a la vista.
  Timer {
    interval: 320; running: true; repeat: true
    onTriggered: {
      if (root.rest > 0) { root.rest--; return }
      var c = root.cases[root.at], last = root.at === root.cases.length - 1
      if (root.step === 0) {
        c = root.cases[++root.at]
        var before = root.at ? root.cases[root.at - 1] : [0, null]
        if (before[1] !== c[1]) { var s = Settings.defaults(); s.slots = c[1]; fake.settings = s }
        if (before[0] !== c[0]) { root.build(c[0]); root.rest = 3 }   // los primeros fotogramas de una ventana van lentos
      } else if (root.step === 1) {
        root.list.contentY = c[3] ? Math.max(0, root.list.contentHeight - root.list.height) : 0
        root.win.startEdit(c[2])                // lo mismo que hace el botón «Edit»
      } else if (root.step === 2) {
        root.judge("editar", "open")
        if (last) {
          running = false
          root.win.contentItem.children[0].grabToImage(function(r) { r.saveToFile("$work/shot.png"); console.log("FIN " + root.cases.length + " casos, " + root.fails + " fallos"); Qt.quit() })
        } else if (c[2] !== "") root.win.saveEdit()
        else root.win.cancelEdit()
      } else if (c[2] !== "") root.judge("tras guardar", "hasCursor")
      root.step = (root.step + 1) % 4
    }
  }
}
QML
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE= \
  timeout 150 quickshell -p "$work/config" --no-color >"$work/log" 2>&1 </dev/null
grep -E "WARN|ERROR" "$work/log" | grep -F "$plugin" | grep -v "window masks" | sort -u
sed -nE 's/^.*qml: (FALLO|FIN) /\1 /p' "$work/log"
[[ -z ${1:-} || ! -s $work/shot.png ]] || magick "$work/shot.png" -background "#0f1316" -flatten "$1"
grep -qE "FIN .* 0 fallos" "$work/log" || { grep -q FIN "$work/log" || tail -15 "$work/log"; exit 1; }
