import QtQuick
import qs.Commons

// Casilla de la ventana: lleno = encendido.
Rectangle {
  id: check

  required property var win
  property bool on: false
  signal toggled()

  width: Style.space(20)
  height: width
  radius: Math.min(Style.cornerRadius, Style.space(4))
  color: on ? win.accent : "transparent"
  border.width: Math.max(1, Style.normalBorderWidth)
  border.color: on || area.containsMouse ? win.accent : win.mutedFg

  Text {
    anchors.centerIn: parent
    visible: check.on
    textFormat: Text.PlainText
    text: "\u{F012C}"
    color: check.win.bg
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  MouseArea {
    id: area
    anchors.fill: parent
    anchors.margins: -Style.space(6)      // más fácil de acertar que el cuadrito
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: check.toggled()
  }
}
