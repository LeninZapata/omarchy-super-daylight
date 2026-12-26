.pragma library

// Qué toca ahora y qué falta por aplicar (DATOS.md, «Reglas»). Puro y con la hora siempre como
// argumento: se prueba con node sin esperar al reloj (tests/schedule.test.mjs).

function pad(n) { return (n < 10 ? "0" : "") + n }

// "2026-12-25T21:00" del día de `date`, `shift` días después.
function stamp(date, shift, time) {
  var d = new Date(date.getFullYear(), date.getMonth(), date.getDate() + shift)
  return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) + "T" + time
}

function clock(date) { return pad(date.getHours()) + ":" + pad(date.getMinutes()) }

function enabledSlots(slots) {
  return slots.filter(function (s) { return s.enabled })
    .sort(function (a, b) { return a.time < b.time ? -1 : 1 })
}

// La última hora encendida que ya pasó; antes de la primera del día, la última de ayer.
function current(slots, now) {
  var on = enabledSlots(slots), t = clock(now)
  if (on.length === 0) return null
  for (var i = on.length - 1; i >= 0; i--)
    if (on[i].time <= t) return { slot: on[i], start: stamp(now, 0, on[i].time) }
  return { slot: on[on.length - 1], start: stamp(now, -1, on[on.length - 1].time) }
}

function next(slots, now) {
  var on = enabledSlots(slots), t = clock(now)
  if (on.length === 0) return null
  for (var i = 0; i < on.length; i++)
    if (on[i].time > t) return { slot: on[i], start: stamp(now, 0, on[i].time) }
  return { slot: on[0], start: stamp(now, 1, on[0].time) }
}

// ¿Sigue la pausa? `until` y `now` en milisegundos. El tope evita una pausa eterna si el reloj salta atrás.
function paused(until, now) { return typeof until === "number" && until > now && until - now <= 480 * 60000 }
function minutesLeft(until, now) { return Math.ceil((until - now) / 60000) }

// Lo que la pantalla debería tener. null = no tocarla. La pausa manda sobre el horario, pero solo si
// hay uno al que volver.
function target(settings, now, pauseUntil) {
  if (!settings || !settings.enabled) return null
  var c = current(settings.slots, now)
  if (!c) return null
  if (paused(pauseUntil, now.getTime()))
    return { source: "pause:" + new Date(pauseUntil).toISOString(), brightness: settings.pause.brightness, temperature: settings.pause.temperature }
  return { source: "slot:" + c.start, brightness: c.slot.brightness, temperature: c.slot.temperature }
}

// Lo que se aplica UNA vez al apagar el plugin: pantalla normal. El sistema no tiene un brillo por
// defecto al que volver, así que se usa el de la pausa; «sin tinte» sí es el estado normal.
function offTarget(settings) { return { source: "off", brightness: settings.pause.brightness, temperature: null } }

// ¿Hay que avisar? `last` = lo último que mandaba (null = recién encendido o sesión nueva: no se avisa,
// no es un cambio). "" | "slot" | "pause" | "pauseOver".
function notice(last, source) {
  if (last === null || last === source) return ""
  if (source.indexOf("pause:") === 0) return "pause"
  return last.indexOf("pause:") === 0 ? "pauseOver" : "slot"
}

// Compara lo que toca con lo último aplicado con éxito, NUNCA con la pantalla: así un cambio a mano
// se respeta hasta el siguiente horario. Si cambió la sesión o `source`, todo queda pendiente aunque
// los valores sean iguales.
function pending(applied, goal, session, monitors) {
  if (!goal) return { applied: applied, temperature: false, brightness: [] }
  var a = applied
  if (!a || a.session !== session || a.source !== goal.source) a = { session: session, source: goal.source, brightness: {} }
  return {
    applied: a,
    temperature: a.temperature !== goal.temperature,   // sin el campo (undefined) también está pendiente
    brightness: monitors.filter(function (m) { return a.brightness[m] !== goal.brightness })
  }
}

// state.json leído del disco: si algo no cuadra se empieza de cero (se vuelve a aplicar todo).
function parseState(raw) {
  try {
    var s = JSON.parse(raw)
    if (s && typeof s.session === "string" && typeof s.source === "string"
        && s.brightness && typeof s.brightness === "object") { delete s.pauseUntil; return s }
  } catch (e) {}
  return null
}

// Lo que se guarda: lo aplicado y el fin de la pausa (hora absoluta: sobrevive a reiniciar el shell).
function serializeState(applied, session, pauseUntil) {
  var out = { session: session }
  for (var key in applied || {}) out[key] = applied[key]
  if (pauseUntil !== null) { out.session = session; out.pauseUntil = new Date(pauseUntil).toISOString() }
  return JSON.stringify(out) + "\n"
}

// Fin de la pausa guardada, en ms; null si no hay o es de otra sesión.
function parsePause(raw, session, now) {
  try {
    var s = JSON.parse(raw), until = Date.parse(s.pauseUntil)
    if (s.session === session && paused(until, now)) return until
  } catch (e) {}
  return null
}

// Horas a las que hyprsunset cambia de perfil por su cuenta y pisa nuestra temperatura.
function profileTimes(conf) {
  var out = [], lines = String(conf || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var m = /^\s*time\s*=\s*(\d{1,2}):(\d{1,2})\s*(#.*)?$/.exec(lines[i])
    if (m && Number(m[1]) < 24 && Number(m[2]) < 60) out.push(pad(Number(m[1])) + ":" + pad(Number(m[2])))
  }
  return out
}

// ¿Alguna de esas horas cayó en (from, to]? Vale también si el equipo durmió días entre medias.
function crossed(times, from, to) {
  for (var i = 0; i < times.length; i++) {
    var p = times[i].split(":")
    for (var shift = 0; shift >= -1; shift--) {
      var at = new Date(to.getFullYear(), to.getMonth(), to.getDate() + shift, Number(p[0]), Number(p[1]))
      if (at > from && at <= to) return true
    }
  }
  return false
}
