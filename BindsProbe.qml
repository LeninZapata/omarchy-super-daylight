import QtQuick
import Quickshell.Io
import "Binds.js" as Binds

// Pregunta a Hyprland qué atajos hay puestos. Una consulta a la vez, acotada por bin/read-binds, y unos
// pocos reintentos cada vez más espaciados: después se para hasta que alguien vuelva a llamar a start().
Item {
  id: probe

  required property string script
  property var delays: [3000, 6000, 12000, 24000]   // ms antes de cada reintento
  property int misses: 0

  signal answered(var taken)              // las combinaciones de otros (Binds.takenBy)
  signal missed()                         // cada respuesta que no sirve
  signal gaveUp()                         // y no quedan reintentos

  function start() {
    retry.stop()
    misses = 0
    run()
  }
  function run() { if (!proc.running) proc.running = true }

  Process {
    id: proc
    command: [probe.script]
    stdout: StdioCollector { onStreamFinished: probe.finish(Binds.takenBy(text)) }
  }
  function finish(taken) {
    if (taken) { misses = 0; answered(taken); return }
    missed()
    if (misses >= delays.length) { gaveUp(); return }
    retry.interval = delays[misses++]
    retry.restart()
  }
  Timer { id: retry; onTriggered: probe.run() }
}
