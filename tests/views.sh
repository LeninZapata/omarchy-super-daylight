#!/usr/bin/env bash
# Fotos de todas las vistas de la ventana en un idioma, SIN enseñarla (como offscreen.sh: no toma el foco ni toca nada),
# y aviso de los textos que no caben. Uso: tests/views.sh <en|es> <carpeta de salida>
set -uo pipefail
lang=${1:?idioma} out=${2:?carpeta de salida}
plugin=$(realpath "$(dirname "$0")/..") work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$work/config" "$out"; echo "$lang" >"$work/language"
for item in "$OMARCHY_PATH"/shell/*; do [[ $(basename "$item") == shell.qml ]] || ln -s "$item" "$work/config/"; done
cp "$plugin/Settings.js" "$plugin/tests/FakeService.qml" "$work/config/"
cat > "$work/config/shell.qml" <<QML
import QtQuick
import Quickshell
import qs.Commons
import "."

ShellRoot {
  id: root
  property var win: null
  property int at: -1
  property bool shoot: false
  Translations { id: strings; directory: "file://$plugin/i18n" }
  FakeService { id: fake }

  property var views: [
    ["list", function() { win.cursor = "18:00" }],
    ["edit", function() { win.startEdit("21:00") }],
    ["repeated", function() { win.draftError = win.t("editor.error.repeated").arg("21:00") }],
    ["new", function() { win.cancelEdit(); win.startEdit("") }],
    ["pause-edit", function() { win.cancelEdit(); win.startEdit("pause") }],
    ["pause-capture", function() { win.capture() }],
    ["pause-taken", function() { win.capturing = false; win.draftError = win.shortcutError("taken", "SUPER + CTRL + ALT + P") }],
    ["pause-no-modifier", function() { win.draftError = win.shortcutError("noModifier", "F9") }],
    ["paused", function() { win.cancelEdit(); fake.pauseUntil = "x" }],
    ["viewing", function() { fake.pauseUntil = null; win.pressView("23:00") }],
    ["factory", function() { win.stopView(); win.cursor = "factory"; win.pressFactory() }],
    ["delete", function() { win.startEdit("06:00"); win.pressDelete("06:00") }],
    ["off", function() { win.cancelEdit(); win.cursor = "on"; fake.set("enabled", false) }],
    ["off-edit", function() { win.startEdit("09:00") }],
    ["broken", function() { win.cancelEdit(); fake.set("enabled", true); fake.settingsError = "21:00: brightness must be 1-100" }]
  ]
  // Un texto cortado con «…» o más ancho que su sitio.
  function cut(item) {
    if (item.visible === false) return
    if (item.truncated === true) console.log("CORTADO " + views[at][0] + ": " + item.text)
    for (var i = 0; i < item.children.length; i++) cut(item.children[i])
  }
  Timer {
    interval: 400; running: true; repeat: true
    onTriggered: {
      if (!root.win) {
        var component = Qt.createComponent("file://$plugin/SettingsWindow.qml")
        if (component.status !== Component.Ready) { console.log("FALLO " + component.errorString()); Qt.quit(); return }
        root.win = component.createObject(root, { service: fake, strings: strings, implicitWidth: 900, implicitHeight: 800, visible: true })
        interval = 700
        return
      }
      interval = 400
      if (root.shoot) {
        root.shoot = false
        root.cut(root.win.contentItem)
        var name = root.views[root.at][0]
        root.win.contentItem.children[0].grabToImage(function(r) { r.saveToFile("$work/" + name + ".png"); if (root.at === root.views.length - 1) { console.log("FIN " + root.views.length + " vistas"); Qt.quit() } })
        return
      }
      if (root.at === root.views.length - 1) return
      root.at++
      root.views[root.at][1]()
      root.shoot = true
    }
  }
}
QML
OMARCHY_LANGUAGE_FILE="$work/language" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE= \
  timeout 60 quickshell -p "$work/config" --no-color >"$work/log" 2>&1 </dev/null
grep -E "WARN|ERROR" "$work/log" | grep -F "$plugin" | sort -u
sed -nE 's/^.*qml: (FALLO|CORTADO|FIN) /\1 /p' "$work/log"
grep -q "qml: FIN" "$work/log" || { tail -15 "$work/log"; exit 1; }
for f in "$work"/*.png; do magick "$f" -background "#0f1316" -flatten "$out/$(basename "$f")"; done
