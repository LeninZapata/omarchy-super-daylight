import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Icono en la barra (ESQUEMA M4.T1): clic izquierdo abre la ventana, clic derecho enciende o apaga.
// Al pasar el ratón dice el horario vigente y el siguiente. No guarda nada: todo va al servicio.
BarWidget {
  id: root
  moduleName: "leninzapata.super-daylight"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: bar && bar.shell ? bar.shell.firstPartyServiceFor("leninzapata.super-daylight") : null
  readonly property bool on: service !== null && service.settings !== null && service.settings.enabled

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function line(key, entry) {
    var s = entry.slot
    return strings.t(key).arg(s.time).arg(strings.t("value.percent").arg(Commons.I18n.formatNumber(s.brightness)))
      .arg(s.temperature === null ? strings.t("value.noTint") : strings.t("value.kelvin").arg(s.temperature))
  }

  function tooltip() {
    if (!service) return ""
    if (service.settingsError) return strings.t("bar.broken")
    if (!on) return strings.t("bar.off")
    if (!service.current || !service.upcoming) return strings.t("bar.empty")
    return line("bar.now", service.current) + "\n" + line("bar.next", service.upcoming)
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F05A8}"
    centerFigures: false
    opacity: root.on ? 1 : 0.45
    tooltipText: root.tooltip()
    onPressed: function(mouseButton) {
      if (!root.service) return
      if (mouseButton === Qt.RightButton) root.service.turnOn(!root.on)
      else root.service.openSettings()
    }
  }
}
