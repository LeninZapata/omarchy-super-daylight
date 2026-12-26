import QtQuick
import "Settings.js" as Settings

// Servicio de mentira para probar la ventana sin enseñarla (offscreen.sh, views.sh): los datos de fábrica y nada más.
QtObject {
  property var settings: Settings.defaults()
  property var current: ({ slot: settings.slots[6] })
  property bool canPreview: settings.enabled
  property var pauseUntil: null
  property string settingsError: ""
  property string shortcutProblem: ""
  property int pauseLeft: 24
  property string pauseEnd: "19:42"
  property var takenChords: []
  function showPreview(b, t) {}
  function endPreview() {}
  function readBinds() {}
  function closeSettings() {}
  // Como el de verdad: ajustes nuevos, así que la lista se vuelve a crear.
  function saveSlot(time, draft) { settings = JSON.parse(JSON.stringify(settings)); return "" }
  function set(key, value) { var s = JSON.parse(JSON.stringify(settings)); s[key] = value; settings = s }
}
