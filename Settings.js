.pragma library

// Ajustes de settings.json: valores de fábrica, rangos y cambios (DATOS.md). ES el único sitio
// donde viven. Puro: se prueba con node (tests/settings.test.mjs). Nada de aquí modifica lo que
// recibe: cada cambio devuelve un objeto nuevo y conserva las claves que no conoce.

var MAX_SLOTS = 24
var BRIGHTNESS = [1, 100]
var TEMPERATURE = [1000, 6500]   // null = sin tinte: hasta 6500 K tiñe en hyprsunset

function defaults() {
  return {
    schemaVersion: 1,
    enabled: true,
    slots: [
      { time: "00:00", enabled: true, brightness: 1, temperature: 2500 },
      { time: "03:00", enabled: false, brightness: 1, temperature: 2500 },
      { time: "06:00", enabled: true, brightness: 18, temperature: 5000 },
      { time: "09:00", enabled: true, brightness: 30, temperature: null },
      { time: "12:00", enabled: false, brightness: 35, temperature: null },
      { time: "15:00", enabled: false, brightness: 30, temperature: null },
      { time: "18:00", enabled: true, brightness: 20, temperature: 4500 },
      { time: "21:00", enabled: true, brightness: 12, temperature: 3500 },
      { time: "22:00", enabled: true, brightness: 5, temperature: 3000 },
      { time: "23:00", enabled: true, brightness: 1, temperature: 2500 }
    ]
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

// { settings, error }. Con un solo dato inválido no se usa NADA del archivo: aplicar la mitad de
// una lista escrita a mano sería peor que no tocar la pantalla.
function parse(raw) {
  var data
  try { data = JSON.parse(raw) } catch (e) { return { settings: null, error: "not valid JSON" } }
  if (!isObject(data)) return { settings: null, error: "not an object" }
  var out = clone(data), base = defaults()
  for (var key in base) if (out[key] === undefined) out[key] = base[key]
  if (typeof out.enabled !== "boolean") return { settings: null, error: "enabled must be true or false" }
  if (!Array.isArray(out.slots)) return { settings: null, error: "slots must be a list" }
  if (out.slots.length > MAX_SLOTS) return { settings: null, error: "more than " + MAX_SLOTS + " slots" }
  var seen = {}
  for (var i = 0; i < out.slots.length; i++) {
    var why = slotProblem(out.slots[i])
    if (!why && seen[out.slots[i].time]) why = "repeated time: " + out.slots[i].time
    if (why) return { settings: null, error: why }
    seen[out.slots[i].time] = true
  }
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
