import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "Settings.js" as Settings
import "Schedule.js" as Schedule

// Servicio del plugin (keepLoaded): cada pocos segundos mira qué horario toca y, solo si algo cambió
// respecto a lo último que aplicó con éxito, lo lleva a la pantalla (DATOS.md, «Reglas»).
Item {
  id: root

  // Los inyecta el shell si existen.
  property var shell: null
  property var manifest: null

  readonly property string pluginId: "leninzapata.super-daylight"
  readonly property string configDir: Quickshell.env("HOME") + "/.config/omarchy/super-daylight"
  readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") + "/omarchy-super-daylight"
  // Cambia con cada inicio de sesión y NO al reiniciar el shell: así se distinguen.
  readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "unknown"

  property bool foldersReady: false
  property var settings: null             // null = sin cargar o archivo roto: no se toca la pantalla
  property string settingsError: ""
  property bool stateLoaded: false
  property var applied: null              // state.json: lo último aplicado con éxito
  property var resetTimes: []             // horas a las que hyprsunset pisa la temperatura
  property var lastCheck: null

  readonly property var monitors: {
    var names = []
    for (var i = 0; i < Quickshell.screens.length; i++) names.push(Quickshell.screens[i].name)
    return names
  }
  onMonitorsChanged: check()

  function script(name) { return decodeURIComponent(Qt.resolvedUrl("bin/" + name).toString().replace(/^file:\/\//, "")) }
  function log(msg) { Quickshell.execDetached(["logger", "-t", "super-daylight", msg]) }

  // ---------------------------------------------------------------- archivos
  Process {
    command: ["mkdir", "-p", root.configDir, root.runtimeDir]
    running: true
    onExited: code => { if (code === 0) root.foldersReady = true; else root.settingsError = "cannot create folders" }
  }

  FileView {
    id: settingsFile
    path: root.foldersReady ? root.configDir + "/settings.json" : ""
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.readSettings(text())
    onFileChanged: reload()
    onLoadFailed: error => {
      if (!root.foldersReady) return
      // Solo si de verdad falta se crea: un fallo de lectura no debe pisar la lista de Lenin.
      if (error === FileViewError.FileNotFound) root.writeSettings(Settings.defaults())
      else { root.settings = null; root.settingsError = "cannot read settings.json" }
    }
  }

  function readSettings(raw) {
    var p = Settings.parse(raw)
    if (p.error && p.error !== settingsError) log("settings.json ignored: " + p.error)
    settings = p.settings
    settingsError = p.error
    check()
  }

  function writeSettings(next) {
    settings = next
    settingsError = ""
    settingsFile.setText(Settings.serialize(next))
    check()
  }

  FileView {
    id: stateFile
    path: root.foldersReady ? root.runtimeDir + "/state.json" : ""
    atomicWrites: true
    printErrors: false
    onLoaded: if (!root.stateLoaded) { root.applied = Schedule.parseState(text()); root.stateLoaded = true; root.check() }
    onLoadFailed: if (root.foldersReady && !root.stateLoaded) { root.stateLoaded = true; root.check() }
  }

  function saveApplied(next) {
    applied = next
    stateFile.setText(JSON.stringify(next || {}) + "\n")
  }

  FileView {
    path: Quickshell.env("HOME") + "/.config/hypr/hyprsunset.conf"
    watchChanges: true
    printErrors: false
    onLoaded: root.resetTimes = Schedule.profileTimes(text())
    onFileChanged: reload()
    onLoadFailed: root.resetTimes = []
  }

  // ----------------------------------------------------------------- revisar
  // Un temporizador corto en vez de uno hasta la próxima hora: vale igual si el reloj salta o si el
  // equipo despierta, y sin nada pendiente solo compara (no lanza procesos).
  Timer {
    interval: 5000
    running: true
    repeat: true
    onTriggered: root.check()
  }

  readonly property int resetMargin: 3000   // hyprsunset cambia en el segundo 0: se espera a que acabe

  function check() {
    if (!stateLoaded || !settings) return
    var now = new Date()
    var to = new Date(now.getTime() - resetMargin)
    var wiped = lastCheck !== null && applied !== null && Schedule.crossed(resetTimes, lastCheck, to)
    lastCheck = to

    if (!settings.enabled) {
      // Apagado: se olvida lo aplicado (al encender se aplica el vigente) y la pantalla no se toca.
      if (applied) saveApplied(null)
      return
    }
    var goal = Schedule.target(settings, now)
    if (!goal) return
    if (wiped) {
      var kept = JSON.parse(JSON.stringify(applied))
      delete kept.temperature
      saveApplied(kept)
      log("hyprsunset profile time: sending the temperature again")
    }
    var p = Schedule.pending(applied, goal, session, monitors)
    if (p.applied !== applied) {
      saveApplied(p.applied)
      temperatureJob.reset()
      brightnessJob.reset()
      log("now " + goal.source + " (" + goal.brightness + "%, " + (goal.temperature === null ? "no tint" : goal.temperature + "K") + ")")
    }
    if (p.temperature) temperatureJob.start(goal, "")
    if (p.brightness.length > 0) brightnessJob.start(goal, p.brightness)
  }

  // ----------------------------------------------------------------- aplicar
  // Una orden a la vez por tipo (Omarchy descarta la que llega mientras otra corre). Si falla, el
  // valor sigue pendiente y check() la relanza pasado `retryAt`.
  component Job: Process {
    property string script: ""
    property string what: ""
    property var goal: null
    property string monitor: ""
    property var retryAt: ({})            // por monitor ("" para la temperatura)
    property var misses: ({})             // veces seguidas que no quedó
    property string lastError: ""

    function reset() { retryAt = {}; misses = {}; lastError = "" }

    function start(nextGoal, monitorNames) {
      if (running) return
      var names = monitorNames === "" ? [""] : monitorNames, now = Date.now()
      for (var i = 0; i < names.length; i++) {
        if (now < (retryAt[names[i]] || 0)) continue
        goal = nextGoal
        monitor = names[i]
        var value = nextGoal[what] === null ? "none" : String(nextGoal[what])
        // timeout: un bus DDC colgado no debe dejar el servicio esperando para siempre.
        exec(["timeout", "30", root.script(script)].concat(monitor ? [monitor] : [], [value]))
        return
      }
    }

    onExited: code => root.finish(this, code)
  }

  Job { id: temperatureJob; what: "temperature"; script: "set-temperature" }
  Job { id: brightnessJob; what: "brightness"; script: "set-brightness" }

  readonly property int maxMisses: 6

  function finish(job, code) {
    var ok = code === 0, key = job.monitor
    if (code === 4) {
      job.misses[key] = (job.misses[key] || 0) + 1
      // Un monitor que nunca devuelve lo pedido: se deja de insistir hasta el siguiente horario.
      if (job.misses[key] >= maxMisses) { ok = true; log(job.what + " " + key + ": giving up until the next slot") }
    }
    if (!ok) {
      // 5 = no responde: Omarchy lo da por ausente 60 s, antes no sirve reintentar.
      job.retryAt[key] = Date.now() + (code === 3 || code === 4 ? 4000 : 65000)
      var why = code === 3 ? "screen is off" : code === 4 ? "did not stick" : "no answer (" + code + ")"
      if (why !== job.lastError) log(job.what + " " + key + ": " + why + ", will retry")
      job.lastError = why
    } else {
      job.lastError = code === 0 ? "" : job.lastError
      // Solo cuenta si mientras corría no cambió el horario.
      if (applied && applied.source === job.goal.source) {
        var next = JSON.parse(JSON.stringify(applied))
        if (key) next.brightness[key] = job.goal.brightness
        else next.temperature = job.goal.temperature
        saveApplied(next)
      }
    }
    Qt.callLater(check)
  }

  // --------------------------------------------------------------------- IPC
  // omarchy-shell leninzapata.super-daylight <fn>
  function change(result) {
    if (result.error) return "error: " + result.error
    writeSettings(result.settings)
    return "ok"
  }

  Commons.ShellIpc {
    target: root.pluginId

    function state(): string {
      var now = new Date(), s = root.settings
      var goal = s ? Schedule.target(s, now) : null
      var p = Schedule.pending(root.applied, goal, root.session, root.monitors)
      var upcoming = s && s.enabled ? Schedule.next(s.slots, now) : null
      return JSON.stringify({
        version: root.manifest && root.manifest.version ? root.manifest.version : "",
        ready: root.stateLoaded && s !== null,
        settingsError: root.settingsError,
        enabled: s ? s.enabled : false,
        current: goal,
        next: upcoming ? upcoming.start : null,
        applied: root.applied,
        pending: { temperature: p.temperature, brightness: p.brightness },
        errors: { temperature: temperatureJob.lastError, brightness: brightnessJob.lastError },
        slots: s ? s.slots : []
      })
    }

    // setSlot 22:30 on 5 3000 · «none» = sin tinte. Si la hora no existe, la crea.
    function setSlot(time: string, on: string, brightness: string, temperature: string): string {
      if (!root.settings) return "error: settings not loaded: " + root.settingsError
      return root.change(Settings.withSlot(root.settings, Settings.slotFromText(time, on, brightness, temperature)))
    }

    function removeSlot(time: string): string {
      if (!root.settings) return "error: settings not loaded: " + root.settingsError
      return root.change(Settings.withoutSlot(root.settings, time))
    }

    function setEnabled(on: string): string {
      if (!root.settings) return "error: settings not loaded: " + root.settingsError
      if (on !== "on" && on !== "off") return "error: use on or off"
      root.writeSettings(Settings.withEnabled(root.settings, on === "on"))
      return on
    }
  }
}
