.pragma library

// Ajustes de settings.json: valores de fábrica, rangos y cambios (DATOS.md). ES el único sitio
// donde viven. Puro: se prueba con node (tests/settings.test.mjs). Nada de aquí modifica lo que
// recibe: cada cambio devuelve un objeto nuevo y conserva las claves que no conoce.

var MAX_SLOTS = 24
var BRIGHTNESS = [1, 100]
var MINUTES = [1, 480]
var TEMPERATURE = [1000, 6500]   // null = sin tinte: hasta 6500 K tiñe en hyprsunset

function defaults() {
  return {
    schemaVersion: 1,
    enabled: true,
    slots: [
      { time: "00:00", enabled: true, brightness: 15, temperature: 3300 },
      { time: "03:00", enabled: false, brightness: 10, temperature: 2500 },
      { time: "06:00", enabled: true, brightness: 50, temperature: 5000 },
      { time: "09:00", enabled: true, brightness: 65, temperature: null },
      { time: "12:00", enabled: false, brightness: 65, temperature: null },
      { time: "15:00", enabled: false, brightness: 55, temperature: null },
      { time: "18:00", enabled: true, brightness: 45, temperature: 5500 },
      { time: "21:00", enabled: true, brightness: 35, temperature: 4200 },
      { time: "22:00", enabled: true, brightness: 30, temperature: 3600 },
      { time: "23:00", enabled: true, brightness: 20, temperature: 3300 }
    ],
    notify: false,
    pause: { minutes: 30, brightness: 55, temperature: null, shortcut: "SUPER + CTRL + ALT + P" }
  }
}

function clone(o) { return JSON.parse(JSON.stringify(o)) }
function isObject(o) { return o !== null && typeof o === "object" && !Array.isArray(o) }
function inRange(v, range) { return typeof v === "number" && Math.floor(v) === v && v >= range[0] && v <= range[1] }
function isTime(t) { return typeof t === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(t) }

// "" si el horario vale; si no, qué tiene mal.
function slotProblem(slot) {
  if (!isObject(slot)) return "slot is not an object"
  if (!isTime(slot.time)) return "bad time: " + JSON.stringify(slot.time)
  if (typeof slot.enabled !== "boolean") return slot.time + ": enabled must be true or false"
  if (!inRange(slot.brightness, BRIGHTNESS)) return slot.time + ": brightness must be 1-100"
  if (slot.temperature !== null && !inRange(slot.temperature, TEMPERATURE)) return slot.time + ": temperature must be 1000-6500 or null"
  return ""
}

// Que la combinación sirva como atajo lo mira Binds.js al ponerla: una mala no invalida el resto.
function pauseProblem(pause) {
  if (!isObject(pause)) return "pause is not an object"
  if (!inRange(pause.minutes, MINUTES)) return "pause: minutes must be 1-480"
  if (!inRange(pause.brightness, BRIGHTNESS)) return "pause: brightness must be 1-100"
  if (pause.temperature !== null && !inRange(pause.temperature, TEMPERATURE)) return "pause: temperature must be 1000-6500 or null"
  if (typeof pause.shortcut !== "string") return "pause: shortcut must be text"
  return ""
}

// { settings, error }. Con un solo dato inválido no se usa NADA del archivo: aplicar la mitad de
// una lista escrita a mano sería peor que no tocar la pantalla.
function parse(raw) {
  var data
  try { data = JSON.parse(raw) } catch (e) { return { settings: null, error: "not valid JSON" } }
  if (!isObject(data)) return { settings: null, error: "not an object" }
  var out = clone(data), base = defaults()
  for (var key in base) if (out[key] === undefined) out[key] = base[key]
  if (typeof out.enabled !== "boolean") return { settings: null, error: "enabled must be true or false" }
  if (typeof out.notify !== "boolean") return { settings: null, error: "notify must be true or false" }
  if (!Array.isArray(out.slots)) return { settings: null, error: "slots must be a list" }
  if (out.slots.length > MAX_SLOTS) return { settings: null, error: "more than " + MAX_SLOTS + " slots" }
  var seen = {}
  for (var i = 0; i < out.slots.length; i++) {
    var why = slotProblem(out.slots[i])
    if (!why && seen[out.slots[i].time]) why = "repeated time: " + out.slots[i].time
    if (why) return { settings: null, error: why }
    seen[out.slots[i].time] = true
  }
  if (isObject(out.pause)) for (key in base.pause) if (out.pause[key] === undefined) out.pause[key] = base.pause[key]
  var bad = pauseProblem(out.pause)
  if (bad) return { settings: null, error: bad }
  sortSlots(out.slots)
  return { settings: out, error: "" }
}

function sortSlots(slots) { slots.sort(function (a, b) { return a.time < b.time ? -1 : a.time > b.time ? 1 : 0 }) }

function serialize(settings) { return JSON.stringify(settings, null, 2) + "\n" }

// Cambia el horario de esa hora o lo añade. { settings, error }.
function withSlot(settings, slot) {
  var why = slotProblem(slot)
  if (why) return { settings: null, error: why }
  var next = clone(settings)
  for (var i = 0; i < next.slots.length; i++) {
    if (next.slots[i].time !== slot.time) continue
    for (var key in slot) next.slots[i][key] = slot[key]
    return { settings: next, error: "" }
  }
  if (next.slots.length >= MAX_SLOTS) return { settings: null, error: "more than " + MAX_SLOTS + " slots" }
  next.slots.push(clone(slot))
  sortSlots(next.slots)
  return { settings: next, error: "" }
}

// Guardar desde la ventana: `oldTime` es la hora que tenía ("" = horario nuevo). Mover un horario a
// una hora ya ocupada se rechaza: pisaría el otro sin avisar.
function withEditedSlot(settings, oldTime, slot) {
  var taken = settings.slots.some(function (s) { return s.time === slot.time && s.time !== oldTime })
  if (taken) return { settings: null, error: "repeated" }
  if (!oldTime && settings.slots.length >= MAX_SLOTS) return { settings: null, error: "full" }
  var old = null
  var base = clone(settings)
  base.slots = base.slots.filter(function (s) { if (s.time === oldTime) old = s; return s.time !== oldTime })
  var merged = old || {}
  for (var key in slot) merged[key] = slot[key]
  return withSlot(base, merged)
}

// Cambia solo los campos de la pausa que traiga `changes`. { settings, error }.
function withPause(settings, changes) {
  var next = clone(settings)
  for (var key in changes) next.pause[key] = changes[key]
  var why = pauseProblem(next.pause)
  return why ? { settings: null, error: why } : { settings: next, error: "" }
}

// −/+ de la ventana: de 5 en 5, cayendo en múltiplos (de 12 sube a 15, no a 17).
function stepMinutes(v, by) {
  var next = by > 0 ? Math.floor(v / 5) * 5 + by : Math.ceil(v / 5) * 5 + by
  return Math.max(5, Math.min(MINUTES[1], next))
}

// Vuelve la LISTA a la de fábrica; lo demás (encendido, pausa, avisos) no se toca.
function withFactorySlots(settings) {
  var next = clone(settings)
  next.slots = defaults().slots
  return next
}

// Hora libre para un horario nuevo: la siguiente media hora en punto desde `now`.
function freeTime(slots, now) {
  var used = {}
  for (var i = 0; i < slots.length; i++) used[slots[i].time] = true
  var m = (Math.floor((now.getHours() * 60 + now.getMinutes()) / 30) + 1) * 30
  for (var n = 0; n < 48; n++, m += 30) {
    var t = shiftTime("00:00", m)
    if (!used[t]) return t
  }
  return "00:00"
}

// "23:50" + 20 = "00:10": la hora da la vuelta.
function shiftTime(time, minutes) {
  var p = time.split(":")
  var m = (((Number(p[0]) * 60 + Number(p[1]) + minutes) % 1440) + 1440) % 1440
  var pad = function (n) { return (n < 10 ? "0" : "") + n }
  return pad(Math.floor(m / 60)) + ":" + pad(m % 60)
}

function clamp(v, range) { return Math.max(range[0], Math.min(range[1], Math.round(v))) }
function clampBrightness(v) { return clamp(v, BRIGHTNESS) }
function clampTemperature(v) { return clamp(Math.round(v / 100) * 100, TEMPERATURE) }

// Color aproximado de esa temperatura, para la muestra de la lista.
var TINTS = [[1000, 255, 56, 0], [2000, 255, 137, 18], [2500, 255, 159, 70], [3000, 255, 177, 110], [4000, 255, 209, 163],
             [5000, 255, 228, 206], [6000, 255, 243, 239], [6500, 255, 255, 255]]
function tint(kelvin) {
  if (kelvin === null) return "#ffffff"
  for (var i = 1; i < TINTS.length; i++) {
    var a = TINTS[i - 1], b = TINTS[i]
    if (kelvin > b[0]) continue
    var f = Math.max(0, (kelvin - a[0]) / (b[0] - a[0])), hex = "#"
    for (var c = 1; c < 4; c++) hex += ("0" + Math.round(a[c] + (b[c] - a[c]) * f).toString(16)).slice(-2)
    return hex
  }
  return "#ffffff"
}

function withoutSlot(settings, time) {
  var next = clone(settings)
  next.slots = next.slots.filter(function (s) { return s.time !== time })
  if (next.slots.length === settings.slots.length) return { settings: null, error: "no slot at " + time }
  return { settings: next, error: "" }
}

function withEnabled(settings, on) {
  var next = clone(settings)
  next.enabled = on === true
  return next
}

function withNotify(settings, on) {
  var next = clone(settings)
  next.notify = on === true
  return next
}

// Lo que llega de la consola, siempre texto: "22:30" "on" "12" "3500" | "none".
function slotFromText(time, on, brightness, temperature) {
  var number = function (s) { return /^\d{1,5}$/.test(s) ? Number(s) : NaN }
  return {
    time: time,
    enabled: on === "on" ? true : on === "off" ? false : on,
    brightness: number(brightness),
    temperature: temperature === "none" ? null : number(temperature)
  }
}
