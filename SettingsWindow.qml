import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Settings.js" as Settings
import "Binds.js" as Binds

// Ventana de ajustes (M4): la lista de horarios y, en la misma fila, el editor de uno (maqueta: REF-5).
// No guarda nada por su cuenta: cada cambio va al servicio, que valida y escribe settings.json.
FloatingWindow {
  id: win

  property var service: null
  property var strings: null

  title: "Super Daylight"                 // fijo: el servicio la busca por este nombre para centrarla
  color: bg

  // ------------------------------------------------------------------ tema
  readonly property color bg: Commons.Color.menu.background
  readonly property color fg: Commons.Color.menu.text
  // Hay temas con el acento casi tan oscuro como el fondo: un botón principal parecería apagado.
  readonly property color accent: readable(Commons.Color.accent)
  readonly property color urgent: readable(Commons.Color.urgent)
  readonly property color mutedFg: Util.alpha(fg, 0.6)
  readonly property color lineColor: Util.alpha(fg, 0.16)
  readonly property color primaryFill: Util.alpha(accent, 0.20)
  readonly property string fontFamily: Style.font.menuFamily

  function luminance(c) {
    var f = function(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
  }
  function readable(c) {
    var a = luminance(c), b = luminance(bg)
    return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05) >= 6 ? c : fg
  }

  // ------------------------------------------------------------------ datos
  readonly property var settings: service ? service.settings : null
  readonly property var slots: settings ? settings.slots : []
  readonly property bool on: settings !== null && settings.enabled
  readonly property string nowTime: service && service.current ? service.current.slot.time : ""
  readonly property var pause: settings ? settings.pause : null
  readonly property bool paused: service !== null && service.pauseUntil !== null
  readonly property bool canPreview: service !== null && service.canPreview

  function t(key) { return strings ? strings.t(key) : key }
  function percent(v) { return t("value.percent").arg(Commons.I18n.formatNumber(v)) }
  function kelvin(v) { return v === null ? t("value.noTint") : t("value.kelvin").arg(v) }

  function introText() {
    if (service && service.settingsError) return t("window.broken").arg(service.settingsError)
    if (!on) return t("window.off")
    if (viewing !== "") return t("window.viewing").arg(viewing)
    return nowTime === "" ? t("window.empty") : t("window.intro")
  }

  // ----------------------------------------------------------------- cursor
  // Lo que se recorre con ↑/↓: los controles de arriba, la pausa y luego los horarios.
  readonly property var stops: ["on", "notify", "factory", "new", "pause"].concat(slots.map(function(s) { return s.time }))
  property string cursor: ""
  property string armed: ""               // «factory» o la hora que espera confirmación
  onCursorChanged: armed = ""

  function moveCursor(step) {
    var i = stops.indexOf(cursor)
    cursor = stops[Math.max(0, Math.min(stops.length - 1, (i < 0 ? 5 : i + step)))]
  }

  function activate(edit) {
    if (cursor === "on") service.turnOn(!on)
    else if (cursor === "notify") service.setNotify(!settings.notify)
    else if (cursor === "factory") pressFactory()
    else if (cursor === "new") startEdit("")
    else if (cursor === "pause" && !edit) service.togglePause()
    else if (cursor !== "") { if (edit) startEdit(cursor); else service.toggleSlot(cursor) }
  }

  // Borrar o reemplazar pide dos pasos: el primero cambia el botón a una pregunta.
  function pressFactory() {
    if (armed !== "factory") { armed = "factory"; return }
    armed = ""
    cancelEdit()
    service.factorySlots()
  }
  function pressDelete(time) {
    if (armed !== time) { armed = time; return }
    armed = ""
    cancelEdit()
    service.deleteSlot(time)
  }

  // -------------------------------------------------------------------- ver
  // Enseña un horario en la pantalla sin editarlo ni guardarlo; usa la misma vista previa que el editor.
  property string viewing: ""             // la hora que se está viendo
  function slotAt(time) {
    for (var i = 0; i < slots.length; i++) if (slots[i].time === time) return slots[i]
    return null
  }
  function pressView(time) {
    var slot = slotAt(time)
    if (viewing === time || !slot) { stopView(); return }
    if (!canPreview) return
    armed = ""
    viewing = time
    service.showPreview(slot.brightness, slot.temperature)
  }
  function stopView() {
    if (viewing === "") return
    viewing = ""
    if (service) service.endPreview()
  }
  // Apagar el plugin o cambiar settings.json a mano mientras se ve: no se queda enseñando algo viejo.
  onCanPreviewChanged: if (!canPreview) stopView()
  onSlotsChanged: {
    if (viewing === "") return
    var slot = slotAt(viewing)
    if (slot) service.showPreview(slot.brightness, slot.temperature)
    else stopView()
  }

  // ----------------------------------------------------------------- edición
  property var draft: null                // null = no se edita
  property string editing: ""             // la hora que tenía o «pause»; "" con draft = horario nuevo
  property string draftError: ""
  readonly property var fields: editing === "pause" ? ["minutes", "brightness", "temperature", "shortcut"] : ["time", "brightness", "temperature"]
  property string field: "brightness"

  function startEdit(time) {
    if (!settings) return
    var from = time === "pause" ? pause : slotAt(time)
    if (!from) {
      // Nuevo: parte de lo que se ve ahora, así nada salta al abrirlo.
      var base = service.current ? service.current.slot : Settings.defaults().slots[3]
      from = { time: Settings.freeTime(slots, new Date()), enabled: true, brightness: base.brightness, temperature: base.temperature }
    }
    armed = ""
    viewing = ""                          // sin endPreview: el borrador la sustituye y no hay parpadeo
    draftError = ""
    editing = time
    if (time !== "") cursor = time        // al cerrar, la lista se queda en esta fila (con el ratón no estaba ahí)
    field = time === "" ? "time" : time === "pause" ? "minutes" : "brightness"
    draft = JSON.parse(JSON.stringify(from))
    preview()
    keys.forceActiveFocus()
  }

  function preview() { if (draft) service.showPreview(draft.brightness, draft.temperature) }

  function setDraft(key, value) {
    if (!draft || draft[key] === value) return
    var next = JSON.parse(JSON.stringify(draft))
    next[key] = value
    draft = next
    draftError = ""
    armed = ""
    if (key === "brightness" || key === "temperature") preview()
  }
  function shiftDraft(minutes) { if (draft) setDraft("time", Settings.shiftTime(draft.time, minutes)) }

  function stepDraftMinutes(by) { if (draft) setDraft("minutes", Settings.stepMinutes(draft.minutes, by)) }

  // Cambiar el atajo: la próxima combinación pulsada va al borrador, si sirve.
  property bool capturing: false
  function capture() { draftError = ""; field = "shortcut"; capturing = true; service.readBinds(); keys.forceActiveFocus() }
  function shortcutError(why, chord) { return t("editor.error." + why).arg(chord) }
  function captured(event) {
    var chord = Binds.chordFromEvent(event)
    if (chord === "") return                // solo modificadores todavía
    capturing = false
    var why = Binds.problem(chord, service.takenChords)
    if (why) draftError = shortcutError(why, chord)
    else setDraft("shortcut", chord)
  }
  // Sin esto Hyprland se quedaría la combinación si ya es un atajo suyo, y además la ejecutaría.
  ShortcutInhibitor { window: win; enabled: win.capturing }

  // «Sin tinte» recuerda la temperatura que había para poder volver a ella.
  property int lastKelvin: 4000
  function toggleTint() {
    if (!draft) return
    if (draft.temperature === null) setDraft("temperature", lastKelvin)
    else { lastKelvin = draft.temperature; setDraft("temperature", null) }
  }

  function changeField(dir, big) {
    if (field === "time") shiftDraft(dir * (big ? 60 : 5))
    else if (field === "minutes") stepDraftMinutes(dir * (big ? 30 : 5))
    else if (field === "shortcut") return
    else if (field === "brightness") setDraft("brightness", Settings.clampBrightness(draft.brightness + dir * (big ? 10 : 1)))
    else setDraft("temperature", Settings.clampTemperature((draft.temperature === null ? 6500 : draft.temperature) + dir * (big ? 500 : 100)))
  }

  function saveEdit() {
    if (!draft) return
    var isPause = editing === "pause", why = isPause ? service.savePause(draft) : service.saveSlot(editing, draft)
    if (why && isPause && why !== "file") { draftError = shortcutError(why, draft.shortcut); return }
    if (why) {
      draftError = why === "repeated" ? t("editor.error.repeated").arg(draft.time)
        : why === "full" ? t("editor.error.full").arg(Settings.MAX_SLOTS) : t("editor.error.file")
      return
    }
    cursor = isPause ? "pause" : draft.time
    cancelEdit()
  }

  // Cierra el editor; el servicio devuelve la pantalla a lo que toca ahora.
  function cancelEdit() {
    draft = null
    capturing = false
    editing = ""
    draftError = ""
    armed = ""
    viewing = ""
    if (service) service.endPreview()
    keys.forceActiveFocus()
  }

  onVisibleChanged: {
    if (!visible) { draft = null; capturing = false; editing = ""; armed = ""; viewing = ""; return }
    cursor = nowTime
    Qt.callLater(function() { keys.forceActiveFocus() })
  }

  // ------------------------------------------------------------------ vista
  component Words: Text {
    textFormat: Text.PlainText
    color: win.fg
    font.family: win.fontFamily
    font.pixelSize: Style.font.body
  }

  // Un horario, o la pausa (isPause): la fila y, si se está editando, sus controles debajo.
  component SlotCard: BorderSurface {
    id: card
    property var slot: ({ time: "", enabled: true, brightness: 1, temperature: null })
    // Check y SlotEditor tienen su propia propiedad `win`: dentro de ellos `win` no es esta ventana.
    readonly property var host: win
    property bool fresh: false            // horario nuevo, aún sin guardar
    property bool isPause: false
    readonly property string key: isPause ? "pause" : slot.time || ""
    readonly property bool lit: isPause ? win.canPreview : shown.enabled === true && win.on
    readonly property bool open: win.draft !== null && (fresh ? win.editing === "" : win.editing === key)
    readonly property bool viewed: !fresh && win.viewing !== "" && win.viewing === key
    readonly property bool isNow: !fresh && !isPause && slot.time === win.nowTime
    readonly property bool hasCursor: !fresh && win.draft === null && win.cursor === key
    readonly property var shown: open ? win.draft : slot
    readonly property int pad: Style.spacing.rowPaddingX

    width: parent ? parent.width : 0
    implicitHeight: row.height + (open ? editor.height + Style.space(14) : 0)
    radius: Style.cornerRadius
    color: Style.controlFill(false, hover.hovered || hasCursor, win.fg, win.accent)
    borderSpec: Border.controlSpec(hover.hovered || hasCursor || open ? "hover-cursor" : "normal", win.fg, win.accent)

    HoverHandler { id: hover }
    onHasCursorChanged: if (hasCursor) Qt.callLater(reveal)
    onOpenChanged: if (open) Qt.callLater(reveal)
    function reveal() {
      if (!list || !card.parent || card.isPause) return   // llega tarde: la lista ya se volvió a crear
      var y = card.mapToItem(list.contentItem, 0, 0).y, gap = Style.space(6)
      var bottom = y + card.height + gap - list.height
      if (y < list.contentY) list.scrollTo(y - gap)
      else if (bottom > list.contentY) list.scrollTo(Math.min(y - gap, bottom))   // si no cabe entera, desde arriba
    }
    // La lista se entera de que la fila creció un fotograma después de abrirla: bajar una sola vez se quedaba
    // corto y los controles de las últimas filas no se veían. Solo al cambiar de tamaño: no pelea con la rueda.
    Connections {
      target: list
      enabled: !card.isPause && (card.open || card.hasCursor)
      function onContentHeightChanged() { Qt.callLater(card.reveal) }
      function onHeightChanged() { Qt.callLater(card.reveal) }
    }

    Rectangle {
      anchors.fill: parent
      radius: card.radius
      color: "transparent"
      border.width: Math.max(2, Style.normalBorderWidth * 2)
      border.color: win.accent
      visible: card.hasCursor || card.open || (card.isPause && win.paused)
    }

    Item {
      id: row
      width: parent.width
      height: Style.space(46)

      Row {
        x: card.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(14)

        Item {
          visible: card.isPause
          width: Style.space(20); height: width
          anchors.verticalCenter: parent.verticalCenter
          Words { anchors.centerIn: parent; text: "\u{F03E4}"; font.pixelSize: Style.font.subtitle }
        }
        Check {
          visible: !card.isPause
          anchors.verticalCenter: parent.verticalCenter
          win: card.host
          on: card.shown.enabled === true
          onToggled: if (card.open) win.setDraft("enabled", !win.draft.enabled); else win.service.toggleSlot(card.slot.time)
        }
        Row {
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(14)
          opacity: card.lit ? 1 : 0.45
          Words { width: Style.space(58); text: card.isPause ? win.t("pause.name") : card.shown.time; font.pixelSize: Style.font.subtitle; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
          Rectangle {
            width: Style.space(150); height: Style.space(6); radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            color: win.lineColor
            Rectangle { width: Math.max(2, parent.width * card.shown.brightness / 100); height: parent.height; radius: parent.radius; color: win.fg }
          }
          Words { width: Style.space(52); horizontalAlignment: Text.AlignRight; text: win.percent(card.shown.brightness); anchors.verticalCenter: parent.verticalCenter }
          Rectangle {
            width: Style.space(16); height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Settings.tint(card.shown.temperature)
          }
          Words { width: Style.space(86); text: win.kelvin(card.shown.temperature); anchors.verticalCenter: parent.verticalCenter }
        }
        Words {
          visible: card.isPause
          anchors.verticalCenter: parent.verticalCenter
          text: win.t("pause.minutes").arg(win.paused && !card.open ? win.service.pauseLeft : card.isPause ? card.shown.minutes : 0)
          font.bold: win.paused && !card.open
        }
        Words {
          visible: card.isPause && !card.open
          anchors.verticalCenter: parent.verticalCenter
          text: win.paused ? win.t("pause.back").arg(win.service.pauseEnd) : card.isPause ? card.shown.shortcut : ""
          color: win.service && win.service.shortcutProblem !== "" && !win.paused ? win.urgent : win.mutedFg
          font.strikeout: win.service !== null && win.service.shortcutProblem !== "" && !win.paused
          font.pixelSize: Style.font.caption
        }
        Rectangle {
          visible: card.isNow
          anchors.verticalCenter: parent.verticalCenter
          width: nowText.implicitWidth + Style.space(14); height: nowText.implicitHeight + Style.space(4)
          radius: Style.space(3)
          color: win.primaryFill
          Words { id: nowText; anchors.centerIn: parent; text: win.t(win.paused ? "pause.after" : "window.now"); color: win.fg; font.pixelSize: Style.font.caption }
        }
      }

      Button {
        anchors.right: mainButton.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        visible: !card.fresh && win.draft === null
        enabled: win.canPreview
        opacity: enabled ? 1 : 0.45
        bordered: true
        fontFamily: win.fontFamily
        text: card.isPause ? win.t(win.paused ? "pause.stop" : "pause.start") : win.t(card.viewed ? "slot.viewStop" : "slot.view")
        foreground: card.viewed || card.isPause ? win.accent : win.fg
        background: card.viewed || card.isPause ? win.primaryFill : "transparent"
        onClicked: if (card.isPause) win.service.togglePause(); else win.pressView(card.slot.time)
      }

      Button {
        id: mainButton
        anchors.right: parent.right
        anchors.rightMargin: card.pad
        anchors.verticalCenter: parent.verticalCenter
        visible: !card.fresh && (win.draft === null || (card.open && !card.isPause))
        bordered: true
        fontFamily: win.fontFamily
        text: !card.open ? win.t("slot.edit") : win.armed === card.slot.time ? win.t("slot.deleteConfirm") : win.t("slot.delete")
        foreground: win.armed !== "" && win.armed === card.slot.time ? win.urgent : win.fg
        onClicked: if (card.open) win.pressDelete(card.slot.time); else win.startEdit(card.key)
      }
    }

    SlotEditor {
      id: editor
      visible: card.open
      win: card.host
      x: card.pad + Style.space(34)
      y: row.height
      width: card.width - x - card.pad
    }
  }

  Item {
    id: keys
    anchors.fill: parent
    focus: true
    readonly property var host: win

    Keys.onPressed: function(event) {
      if (!win.service) return
      if (win.capturing) {
        if (event.key === Qt.Key_Escape) win.capturing = false
        else win.captured(event)
        event.accepted = true
        return
      }
      var k = event.key, step = k === Qt.Key_Up ? -1 : k === Qt.Key_Down ? 1 : 0
      var side = k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : 0
      var enter = k === Qt.Key_Return || k === Qt.Key_Enter
      if (win.draft) {
        if (k === Qt.Key_Escape) { if (win.armed !== "") win.armed = ""; else win.cancelEdit() }
        else if (enter) { if (win.armed !== "") win.pressDelete(win.editing); else win.saveEdit() }
        else if (step) win.field = win.fields[Math.max(0, Math.min(win.fields.length - 1, win.fields.indexOf(win.field) + step))]
        else if (side) win.changeField(side, (event.modifiers & Qt.ShiftModifier) !== 0)
        else if (k === Qt.Key_Space && win.editing !== "pause") win.setDraft("enabled", !win.draft.enabled)
        else if (k === Qt.Key_C && win.editing === "pause") win.capture()
        else if (k === Qt.Key_T) win.toggleTint()
        else if (k === Qt.Key_Delete && win.editing !== "" && win.editing !== "pause") win.pressDelete(win.editing)
        else return
      } else {
        if (k === Qt.Key_Escape) { if (win.armed !== "") win.armed = ""; else if (win.viewing !== "") win.stopView(); else win.service.closeSettings() }
        else if (step) win.moveCursor(step)
        else if (enter) { if (win.armed === "factory") win.pressFactory(); else win.activate(true) }
        else if (k === Qt.Key_Space) win.activate(false)
        else if (k === Qt.Key_V) win.pressView(win.cursor)
        else if (k === Qt.Key_P) win.service.togglePause()
        else if (k === Qt.Key_N) win.startEdit("")
        else return
      }
      event.accepted = true
    }

    MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }

    Column {
      id: layout
      anchors.fill: parent
      anchors.margins: Style.spacing.panelPadding
      spacing: Style.space(12)

      // ---- cabecera
      Item {
        id: header
        width: parent.width
        height: Style.space(36)
        Words {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          text: "\u{F05A8}  " + win.t("plugin.name")
          color: win.accent
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Row {
          anchors.right: parent.right
          anchors.rightMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(10)
          Words {
            anchors.verticalCenter: parent.verticalCenter
            text: win.t("window.notify")
            color: win.cursor === "notify" && win.draft === null ? win.accent : win.mutedFg
            font.bold: win.cursor === "notify" && win.draft === null
          }
          Check {
            anchors.verticalCenter: parent.verticalCenter
            win: keys.host
            on: keys.host.settings !== null && keys.host.settings.notify
            onToggled: keys.host.service.setNotify(!on)
          }
          Item { width: Style.space(14); height: 1 }
          Words {
            anchors.verticalCenter: parent.verticalCenter
            text: win.t("window.on")
            color: win.cursor === "on" && win.draft === null ? win.accent : win.fg
            font.bold: win.cursor === "on" && win.draft === null
          }
          Check { anchors.verticalCenter: parent.verticalCenter; win: keys.host; on: keys.host.on; onToggled: keys.host.service.turnOn(!keys.host.on) }
        }
        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: Math.max(1, Style.normalBorderWidth); color: win.lineColor }
      }

      Item {
        id: actions
        width: parent.width
        height: actionButtons.height
        Words {
          anchors.left: parent.left
          anchors.right: actionButtons.left
          anchors.rightMargin: Style.space(12)
          anchors.verticalCenter: parent.verticalCenter
          text: win.introText()
          color: win.service && win.service.settingsError ? win.urgent : win.mutedFg
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
        Row {
          id: actionButtons
          anchors.right: parent.right
          spacing: Style.space(8)
          enabled: win.settings !== null && win.draft === null
          opacity: enabled ? 1 : 0.45
          Button {
            text: win.armed === "factory" ? win.t("window.factoryConfirm") : win.t("window.factory")
            foreground: win.armed === "factory" ? win.urgent : win.fg
            bordered: true
            hasCursor: win.cursor === "factory" && win.draft === null
            fontFamily: win.fontFamily
            onClicked: win.pressFactory()
          }
          Button {
            text: "+  " + win.t("window.new")
            bordered: true
            hasCursor: win.cursor === "new" && win.draft === null
            foreground: win.accent; background: win.primaryFill
            fontFamily: win.fontFamily
            onClicked: win.startEdit("")
          }
        }
      }

      // ---- pausa: fija, no se desplaza con la lista
      SlotCard {
        id: pauseCard
        isPause: true
        visible: win.pause !== null
        slot: win.pause || ({ minutes: 0, brightness: 1, temperature: null, shortcut: "" })
      }

      // ---- lista
      Flickable {
        id: list
        width: parent.width
        height: layout.height - header.height - actions.height - pauseCard.height - footer.height - 4 * layout.spacing
        contentHeight: listCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // Con movimiento, para que se vea que la lista bajó. No es un Behavior: la rueda debe ir directa.
        function scrollTo(y) {
          slide.stop()
          slide.to = Math.max(0, Math.min(contentHeight - height, y))
          if (slide.to !== contentY) slide.start()
        }
        onMovementStarted: slide.stop()
        NumberAnimation { id: slide; target: list; property: "contentY"; duration: Style.duration(160); easing.type: Easing.OutCubic }

        Column {
          id: listCol
          width: parent.width
          spacing: Style.space(6)
          SlotCard { fresh: true; visible: open }
          Repeater {
            model: win.slots
            SlotCard { slot: modelData }
          }
        }
      }

      // ---- pie: teclas
      Flow {
        id: footer
        width: parent.width
        spacing: Style.space(10)
        Repeater {
          model: win.capturing ? [{ keys: "esc", hint: "hint.cancel" }]
            : win.armed !== "" ? [{ keys: "enter", hint: "hint.confirm" }, { keys: "esc", hint: "hint.cancel" }]
            : win.draft !== null
            ? [{ keys: "↑/↓", hint: "hint.move" }, { keys: "←/→", hint: "hint.change" }, { keys: "t", hint: "hint.tint" }]
              .concat(win.editing === "pause" ? [{ keys: "c", hint: "hint.capture" }] : win.editing !== "" ? [{ keys: win.t("key.delete"), hint: "hint.delete" }] : [])
              .concat([{ keys: "enter", hint: "hint.save" }, { keys: "esc", hint: "hint.cancel" }])
            : [{ keys: "↑/↓", hint: "hint.move" }, { keys: win.t("key.space"), hint: "hint.toggle" }, { keys: "enter", hint: "hint.edit" },
               { keys: "v", hint: "hint.view" }, { keys: "p", hint: "hint.pause" }, { keys: "n", hint: "hint.new" },
               { keys: "esc", hint: win.viewing !== "" ? "hint.back" : "hint.close" }]
          delegate: Row {
            required property var modelData
            spacing: Style.space(4)
            Rectangle {
              radius: Style.space(3)
              color: Util.alpha(win.fg, 0.07)
              width: keyText.implicitWidth + Style.space(10)
              height: Style.space(18)
              Words { id: keyText; anchors.centerIn: parent; text: modelData.keys; color: win.mutedFg; font.pixelSize: Style.font.caption }
            }
            Words { anchors.verticalCenter: parent.verticalCenter; text: win.t(modelData.hint); color: win.mutedFg; font.pixelSize: Style.font.caption }
          }
        }
      }
    }
  }
}
