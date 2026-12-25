.pragma library

// Atajo de la pausa (ESQUEMA M5.T2): se pone en caliente con `hyprctl eval`, nunca en bindings.lua, y se
// repone tras cada recarga de Hyprland. Puro (tests/binds.test.mjs). Idea de super-mouse-gestures/Shortcut.js.

var MODS = ["SUPER", "CTRL", "ALT", "SHIFT"]
var ALIAS = { CONTROL: "CTRL", META: "SUPER", WIN: "SUPER", MOD4: "SUPER" }
var MODMASK = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]
var DESC = "Super Daylight: pause"        // así se reconoce el nuestro en `hyprctl binds -j`
var COMMAND = "omarchy-shell leninzapata.super-daylight togglePause"

// "super ctrl+p" → "SUPER + CTRL + P"; "" si no es una combinación de modificadores y UNA tecla.
function chord(text) {
  if (typeof text !== "string") return ""
  var parts = text.toUpperCase().split(/[\s+]+/).filter(function (t) { return t !== "" })
  for (var i = 0; i < parts.length; i++) {
    if (!/^[A-Z0-9_]+$/.test(parts[i])) return ""
    parts[i] = ALIAS[parts[i]] || parts[i]
  }
  var key = parts.pop()
  if (!key || MODS.indexOf(key) >= 0) return ""
  for (i = 0; i < parts.length; i++) if (MODS.indexOf(parts[i]) < 0) return ""
  return MODS.filter(function (m) { return parts.indexOf(m) >= 0 }).concat([key]).join(" + ")
}

// "" si vale. Con solo Shift (o nada) se comería esa letra al escribir en cualquier sitio.
// `taken` = combinaciones de otros (takenBy); null = no se pudieron leer.
function problem(text, taken) {
  var c = chord(text)
  if (!c) return "invalid"
  if (!/^(SUPER|CTRL|ALT)\b/.test(c)) return "noModifier"
  return taken && taken[c] ? "taken" : ""
}

// `hyprctl binds -j` → { "SUPER + P": true, … } solo con lo que NO es nuestro; null si no se entendió.
function takenBy(json) {
  var list
  try { list = JSON.parse(json) } catch (e) { return null }
  if (!Array.isArray(list)) return null
  var out = {}
  list.forEach(function (b) {
    if (!b || b.mouse || b.description === DESC) return
    var mods = MODMASK.filter(function (m) { return (Number(b.modmask) || 0) & m[0] }).map(function (m) { return m[1] })
    var c = chord(mods.concat([String(b.key || "")]).join(" + "))
    if (c) out[c] = true
  })
  return out
}

// El nuestro se guarda en _G y se quita con :remove(): hl.unbind borraría también lo que otro haya
// puesto en esa tecla. Vale igual si el shell murió sin soltarlo.
var RELEASE = "if _G.super_daylight_pause then pcall(function() _G.super_daylight_pause:remove() end) "
  + "_G.super_daylight_pause = nil end"

// Tecla pulsada en la ventana (evento de Qt) → combinación; "" mientras solo haya modificadores.
// Los números son Qt.Key_* y Qt.*Modifier: aquí no hay objeto Qt al probar con node.
var KEYS = { 0x20: "SPACE", 0x01000001: "TAB", 0x01000002: "TAB", 0x01000003: "BACKSPACE", 0x01000004: "RETURN",
  0x01000005: "KP_ENTER", 0x01000006: "INSERT", 0x01000007: "DELETE", 0x01000010: "HOME", 0x01000011: "END",
  0x01000012: "LEFT", 0x01000013: "UP", 0x01000014: "RIGHT", 0x01000015: "DOWN", 0x01000016: "PAGE_UP", 0x01000017: "PAGE_DOWN" }
function chordFromEvent(event) {
  var k = event.key, m = event.modifiers, key = KEYS[k] || ""
  if ((k >= 0x30 && k <= 0x39) || (k >= 0x41 && k <= 0x5a)) key = String.fromCharCode(k)
  else if (k >= 0x01000030 && k <= 0x0100003b) key = "F" + (k - 0x01000030 + 1)
  if (!key) return ""
  return chord([m & 0x10000000 ? "SUPER" : "", m & 0x04000000 ? "CTRL" : "", m & 0x08000000 ? "ALT" : "",
    m & 0x02000000 ? "SHIFT" : "", key].filter(function (t) { return t }).join(" + "))
}

// `text` ya comprobado con problem(): solo letras, números, _ y +.
function bindLua(text) {
  return RELEASE + "; _G.super_daylight_pause = hl.bind(\"" + chord(text) + "\", hl.dsp.exec_cmd(\"" + COMMAND
    + "\"), { description = \"" + DESC + "\" })"
}
