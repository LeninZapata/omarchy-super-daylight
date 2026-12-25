import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Settings.js" as Settings

// Controles de un horario (M4.T3). El borrador vive en la ventana (win.draft), no aquí: la lista se
// vuelve a crear cada vez que cambia settings.json y con ella se perdería.
Column {
  id: editor

  required property var win
  readonly property bool isPause: win.editing === "pause"
  readonly property var draft: Object.assign({ time: "00:00", minutes: 0, brightness: 1, temperature: null, shortcut: "" }, win.draft || {})
  readonly property real labelWidth: Style.space(120)
  readonly property real sliderWidth: Math.max(Style.space(160), width - labelWidth - Style.space(270))

  spacing: Style.space(10)

  component Label: Text {
    textFormat: Text.PlainText
    color: editor.win.fg
    font.family: editor.win.fontFamily
    font.pixelSize: Style.font.body
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  }

  // Una fila con su nombre; con el teclado encima, el nombre va en acento.
  component Field: Row {
    id: field
    property string name: ""
    property string label: ""
    spacing: Style.space(10)
    height: Style.space(30)
    Label {
      width: editor.labelWidth
      text: (editor.win.field === field.name ? "› " : "") + field.label
      elide: Text.ElideRight
      color: editor.win.field === field.name ? editor.win.accent : editor.win.fg
      font.bold: editor.win.field === field.name
    }
  }

  component Step: Button {
    bordered: true
    fontFamily: editor.win.fontFamily
    anchors.verticalCenter: parent.verticalCenter
  }

  component Digits: Label { width: Style.space(28); horizontalAlignment: Text.AlignHCenter; font.bold: true }

  Field {
    name: "minutes"
    visible: editor.isPause
    label: editor.win.t("editor.duration")
    Step { text: "−"; onClicked: editor.win.stepDraftMinutes(-5) }
    Label { width: Style.space(70); horizontalAlignment: Text.AlignHCenter; font.bold: true; text: editor.win.t("pause.minutes").arg(editor.draft.minutes) }
    Step { text: "+"; onClicked: editor.win.stepDraftMinutes(5) }
  }

  Field {
    name: "time"
    visible: !editor.isPause
    label: editor.win.t("editor.time")
    Step { text: "−"; onClicked: editor.win.shiftDraft(-60) }
    Digits { text: editor.draft.time.slice(0, 2) }
    Step { text: "+"; onClicked: editor.win.shiftDraft(60) }
    Label { text: ":"; font.bold: true }
    Step { text: "−"; onClicked: editor.win.shiftDraft(-5) }
    Digits { text: editor.draft.time.slice(3) }
    Step { text: "+"; onClicked: editor.win.shiftDraft(5) }
  }

  Field {
    name: "brightness"
    label: editor.win.t("editor.brightness")
    PanelSlider {
      width: editor.sliderWidth
      anchors.verticalCenter: parent.verticalCenter
      minimum: Settings.BRIGHTNESS[0]; maximum: Settings.BRIGHTNESS[1]; step: 1; integer: true
      value: editor.draft.brightness
      trackColor: editor.win.lineColor; fillColor: editor.win.accent; knobColor: editor.win.fg
      onMoved: function(v) { editor.win.setDraft("brightness", Settings.clampBrightness(v)) }
    }
    Label { text: editor.win.percent(editor.draft.brightness); font.bold: true }
  }

  Field {
    name: "temperature"
    label: editor.win.t("editor.temperature")
    Item {
      width: editor.sliderWidth
      height: parent.height
      opacity: editor.draft.temperature === null ? 0.4 : 1
      Rectangle {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.margins: warm.knobSize / 2
        anchors.verticalCenter: parent.verticalCenter
        height: warm.trackHeight; radius: height / 2
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: Settings.tint(1000) }
          GradientStop { position: 0.18; color: Settings.tint(2000) }
          GradientStop { position: 0.36; color: Settings.tint(3000) }
          GradientStop { position: 0.73; color: Settings.tint(5000) }
          GradientStop { position: 1; color: Settings.tint(6500) }
        }
      }
      PanelSlider {
        id: warm
        anchors.left: parent.left; anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        minimum: Settings.TEMPERATURE[0]; maximum: Settings.TEMPERATURE[1]; step: 100
        value: editor.draft.temperature === null ? Settings.TEMPERATURE[1] : editor.draft.temperature
        trackColor: "transparent"; fillColor: "transparent"; knobColor: editor.win.fg
        // Moverlo quita el «sin tinte».
        onMoved: function(v) { editor.win.setDraft("temperature", Settings.clampTemperature(v)) }
      }
    }
    Label { width: Style.space(76); text: editor.win.kelvin(editor.draft.temperature); font.bold: true }
    Check {
      anchors.verticalCenter: parent.verticalCenter
      win: editor.win
      on: editor.draft.temperature === null
      onToggled: editor.win.toggleTint()
    }
    Label { text: editor.win.t("editor.noTint"); font.pixelSize: Style.font.caption }
  }

  Field {
    name: "shortcut"
    visible: editor.isPause
    label: editor.win.t("editor.shortcut")
    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: chordText.implicitWidth + Style.space(16); height: Style.space(24)
      radius: Style.space(3)
      color: Util.alpha(editor.win.fg, editor.win.capturing ? 0.16 : 0.07)
      Label {
        id: chordText
        anchors.centerIn: parent
        anchors.verticalCenter: undefined
        text: editor.win.capturing ? editor.win.t("editor.pressKeys") : editor.draft.shortcut
        font.pixelSize: Style.font.caption
      }
    }
    Step { visible: !editor.win.capturing; text: editor.win.t("editor.capture"); onClicked: editor.win.capture() }
  }

  Item {
    width: parent.width
    height: buttons.height
    Text {
      anchors.left: parent.left
      anchors.right: buttons.left
      anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: editor.win.draftError !== "" ? editor.win.draftError
        : editor.win.canPreview ? "●  " + editor.win.t("editor.preview") : editor.win.t("editor.noPreview")
      color: editor.win.draftError !== "" ? editor.win.urgent : editor.win.canPreview ? editor.win.accent : editor.win.mutedFg
      font.family: editor.win.fontFamily
      font.pixelSize: Style.font.caption
      elide: Text.ElideRight
    }
    Row {
      id: buttons
      anchors.right: parent.right
      spacing: Style.space(8)
      Button { text: editor.win.t("editor.cancel"); bordered: true; fontFamily: editor.win.fontFamily; onClicked: editor.win.cancelEdit() }
      Button {
        text: editor.win.t("editor.save"); bordered: true; fontFamily: editor.win.fontFamily
        foreground: editor.win.accent; background: editor.win.primaryFill
        onClicked: editor.win.saveEdit()
      }
    }
  }
}
