import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "kmichaels.resources"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property int cpuPercent: -1
  property int ramPercent: -1
  // Only on Oberon: the PS5's own sensor.
  property int degrees: -1
  property real lastTotal: -1
  property real lastIdle: -1

  function percent(value) {
    return value < 0 ? "—" : strings.t("percent").arg(Commons.I18n.formatNumber(value))
  }

  function updateStats(text) {
    const cpu = text.match(/^cpu[ \t]+((?:[0-9]+[ \t]+){7}[0-9]+)/m)
    const totalMemory = text.match(/^MemTotal:[ \t]+([0-9]+)[ \t]+kB$/m)
    const available = text.match(/^MemAvailable:[ \t]+([0-9]+)[ \t]+kB$/m)
    const sensor = text.match(/^PS5Temp:[ \t]+([0-9]+)$/m)
    cpuPercent = -1
    ramPercent = -1
    degrees = sensor ? Math.round(Number(sensor[1]) / 1000) : -1
    if (cpu) {
      // The first eight counters omit guest time (already counted in user/nice).
      const ticks = cpu[1].trim().split(/\s+/).map(Number)
      const total = ticks.reduce((sum, tick) => sum + tick, 0)
      const idle = ticks[3] + ticks[4]
      if (lastTotal >= 0 && total > lastTotal && idle >= lastIdle) {
        const busy = 1 - (idle - lastIdle) / (total - lastTotal)
        cpuPercent = Math.round(100 * Math.max(0, Math.min(1, busy)))
      }
      lastTotal = total
      lastIdle = idle
    } else {
      lastTotal = -1
      lastIdle = -1
    }
    if (totalMemory && available && Number(totalMemory[1]) > 0) {
      const used = 1 - Number(available[1]) / Number(totalMemory[1])
      ramPercent = Math.round(100 * Math.max(0, Math.min(1, used)))
    }
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Timer {
    interval: 3000
    repeat: true
    running: root.visible
    triggeredOnStart: true
    onTriggered: if (!sample.running) sample.running = true
  }

  Process {
    id: sample
    command: ["sh", "-c", "cat /proc/stat /proc/meminfo; sed 's/^/PS5Temp: /' /sys/devices/platform/ps5-fan/hwmon/hwmon*/temp1_input 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: root.updateStats(text)
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: strings.t("label").arg(root.percent(root.cpuPercent)).arg(root.percent(root.ramPercent))
      + (root.degrees < 0 ? "" : strings.t("temperature").arg(Commons.I18n.formatNumber(root.degrees)))
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton && root.bar) root.bar.run("xdg-terminal-exec btop")
    }
  }
}
