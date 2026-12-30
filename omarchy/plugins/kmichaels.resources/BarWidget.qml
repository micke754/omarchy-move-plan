import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// CPU, GPU and RAM in the bar. A click opens a small panel with the apps that use the most.
Panel {
  id: root
  moduleName: "kmichaels.resources"
  ipcTarget: "kmichaels.resources"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property int cpuPercent: -1
  property int ramPercent: -1
  // Only on Oberon: the PS5's own sensor.
  property int degrees: -1
  property real lastTotal: -1
  property real lastIdle: -1
  property real memoryTotal: 0
  property real memoryUsed: 0

  // Hidden in the bar and the panel without amdgpu's counters.
  property int gpuPercent: -1
  property string gpuDetail: ""

  // The panel: one row for each program, with its processes added up.
  property var apps: []
  property bool byCpu: false
  property string confirming: ""
  property var lastTicks: ({})
  property real lastSample: 0
  // The desktop itself. Quitting one of these would end the session or its sound.
  readonly property var keep: ["Hyprland", "quickshell", "systemd", "(sd-pam)", "uwsm", "dbus-broker",
    "dbus-broker-lau", "dbus-daemon", "pipewire", "pipewire-pulse", "wireplumber", "Xwayland", "hypridle",
    "hyprlock", "gnome-keyring-d", "bash", "sh", "xdg-desktop-por"]

  onOpenedChanged: {
    confirming = ""
    lastTicks = ({})
    lastSample = 0
    if (opened && !processes.running) processes.running = true
  }

  function size(kilobytes) {
    const gigabytes = kilobytes / 1048576
    return gigabytes >= 1 ? strings.t("gigabytes").arg(Commons.I18n.formatNumber(gigabytes, 1))
      : strings.t("megabytes").arg(Commons.I18n.formatNumber(Math.round(kilobytes / 1024)))
  }

  // From "gpu,<percent>,<temperature>,<clock>,<own memory>,<shared memory>".
  // Any of these may be missing: millidegrees, hertz, and bytes of its own and of normal memory.
  function updateGpu(busy, temperature, clock, own, shared) {
    const details = []
    if (temperature) details.push(strings.t("degrees").arg(Commons.I18n.formatNumber(Math.round(Number(temperature) / 1000))))
    if (clock) details.push(strings.t("gigahertz").arg(Commons.I18n.formatNumber(Number(clock) / 1e9, 1)))
    if (own || shared) details.push(size((Number(own) + Number(shared)) / 1024))
    gpuDetail = details.join(" · ")
    gpuPercent = busy ? Number(busy) : -1
  }

  // Lines are "cores <n> <ticks per second> <my uid>", "graphics <bytes>", then
  // "<pid> <uid> <kB> <ticks> <name>".
  function updateApps(text) {
    const now = Date.now()
    const seconds = lastSample > 0 ? (now - lastSample) / 1000 : 0
    const ticks = {}
    const found = {}
    let capacity = 0
    let me = ""
    for (const line of text.split("\n")) {
      const part = line.split(" ")
      if (part[0] === "cores") {
        capacity = Number(part[1]) * Number(part[2])
        me = part[3]
      } else if (part[0] === "graphics") {
        // Kept in normal memory on machines without their own, and in no program's count.
        const kilobytes = Number(part[1]) / 1024
        if (kilobytes > 307200)
          found["graphics"] = { name: strings.t("graphics"), pids: [], memory: kilobytes, cpu: 0, quit: false }
      } else if (part.length >= 5) {
        const pid = part[0]
        const name = part.slice(4).join(" ")
        const app = found["app " + name] || (found["app " + name] = { name: name, pids: [], memory: 0, cpu: 0, quit: true })
        app.pids.push(pid)
        app.memory += Number(part[2])
        ticks[pid] = Number(part[3])
        if (seconds > 0 && capacity > 0 && lastTicks[pid] !== undefined)
          app.cpu += 100 * Math.max(0, ticks[pid] - lastTicks[pid]) / seconds / capacity
        if (part[1] !== me || keep.indexOf(name) >= 0) app.quit = false
      }
    }
    lastTicks = ticks
    lastSample = now
    apps = Object.values(found)
  }

  readonly property var topApps: apps.slice().sort((a, b) => byCpu ? b.cpu - a.cpu || b.memory - a.memory : b.memory - a.memory).slice(0, 6)

  // The first press asks, the second one quits. The program may still ask to save.
  function quit(app) {
    if (confirming !== app.name) {
      confirming = app.name
      return
    }
    confirming = ""
    stop.command = ["kill", "--"].concat(app.pids)
    stop.running = true
  }

  function percent(value) {
    return value < 0 ? "—" : strings.t("percent").arg(Commons.I18n.formatNumber(value))
  }

  function updateStats(text) {
    const cpu = text.match(/^cpu[ \t]+((?:[0-9]+[ \t]+){7}[0-9]+)/m)
    const totalMemory = text.match(/^MemTotal:[ \t]+([0-9]+)[ \t]+kB$/m)
    const available = text.match(/^MemAvailable:[ \t]+([0-9]+)[ \t]+kB$/m)
    const sensor = text.match(/^PS5Temp:[ \t]+([0-9]+)$/m)
    const gpu = text.match(/^gpu,(.*)$/m)
    updateGpu(...(gpu ? gpu[1] : ",,,,").split(","))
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
      memoryTotal = Number(totalMemory[1])
      memoryUsed = memoryTotal - Number(available[1])
      const used = memoryUsed / memoryTotal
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
    command: ["sh", "-c", "cat /proc/stat /proc/meminfo; sed 's/^/PS5Temp: /' /sys/devices/platform/ps5-fan/hwmon/hwmon*/temp1_input 2>/dev/null; "
      + "for d in /sys/class/drm/card*/device; do [ -r $d/gpu_busy_percent ] || continue; "
      + "echo \"gpu,$(cat $d/gpu_busy_percent),$(cat $d/hwmon/hwmon*/temp1_input),$(cat $d/hwmon/hwmon*/freq1_input),"
      + "$(cat $d/mem_info_vram_used),$(cat $d/mem_info_gtt_used)\"; break; done 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: root.updateStats(text)
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.opened
    onTriggered: if (!processes.running) processes.running = true
  }

  Process {
    id: processes
    // RssAnon and RssShmem leave out the libraries that programs share.
    command: ["sh", "-c", "echo cores $(nproc) $(getconf CLK_TCK) $(id -u); "
      + "cat /sys/class/drm/card*/device/mem_info_gtt_used 2>/dev/null | sed 's/^/graphics /'; "
      + "awk 'FNR == 1 { split(FILENAME, path, \"/\"); pid = path[3] } "
      + "path[4] == \"stat\" { sub(/.*\\) /, \"\"); ticks[pid] = $12 + $13; next } "
      + "/^Name:/ { sub(/^Name:[ \\t]*/, \"\"); name = $0 } /^Uid:/ { uid = $2 } "
      + "/^RssAnon:/ { memory = $2 } /^RssShmem:/ { print pid, uid, memory + $2, ticks[pid] + 0, name }' "
      + "/proc/[0-9]*/stat /proc/[0-9]*/status 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: root.updateApps(text)
    }
  }

  Process { id: stop }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: strings.t("barCpu").arg(root.percent(root.cpuPercent))
      + (root.gpuPercent < 0 ? "" : strings.t("barGpu").arg(root.percent(root.gpuPercent)))
      + strings.t("barRam").arg(root.percent(root.ramPercent))
      + (root.degrees < 0 ? "" : strings.t("temperature").arg(Commons.I18n.formatNumber(root.degrees)))
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(320))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(14)

        Meter {
          label: strings.t("cpu")
          detail: root.degrees < 0 ? "" : strings.t("degrees").arg(Commons.I18n.formatNumber(root.degrees))
          value: root.cpuPercent
        }

        Meter {
          visible: root.gpuPercent >= 0
          label: strings.t("gpu")
          detail: root.gpuDetail
          value: root.gpuPercent
        }

        Meter {
          label: strings.t("memory")
          detail: strings.t("of").arg(root.size(root.memoryUsed)).arg(root.size(root.memoryTotal))
          value: root.ramPercent
        }

        PanelSeparator { foreground: root.bar.foreground }

        Item {
          width: parent.width
          implicitHeight: sortByMemory.implicitHeight

          PanelSectionHeader {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: strings.t("top")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          Row {
            anchors.right: parent.right
            spacing: Style.space(4)

            SortButton { text: strings.t("cpu"); active: root.byCpu; onClicked: root.byCpu = true }
            SortButton { id: sortByMemory; text: strings.t("memory"); active: !root.byCpu; onClicked: root.byCpu = false }
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(2)

          Repeater {
            model: root.topApps

            Item {
              id: row
              required property var modelData
              readonly property bool asking: root.confirming === modelData.name

              width: parent.width
              implicitHeight: Style.space(24)

              HoverHandler { id: hover }

              Label {
                anchors.left: parent.left
                anchors.right: figures.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.name
                elide: Text.ElideRight
              }

              Row {
                id: figures
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(8)

                Label {
                  visible: !quitButton.visible
                  text: root.byCpu ? strings.t("percent").arg(Commons.I18n.formatNumber(row.modelData.cpu, 1)) : root.size(row.modelData.memory)
                  opacity: 0.6
                }

                Button {
                  id: quitButton
                  visible: row.modelData.quit && (hover.hovered || row.asking)
                  text: row.asking ? strings.t("confirmQuit") : strings.t("quit")
                  foreground: row.asking ? Commons.Color.urgent : root.bar.foreground
                  fontFamily: root.bar.fontFamily
                  fontSize: Style.font.caption
                  verticalPadding: Style.space(2)
                  bordered: true
                  onClicked: root.quit(row.modelData)
                }
              }
            }
          }
        }

        PanelSeparator { foreground: root.bar.foreground }

        Button {
          width: parent.width
          text: strings.t("details")
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: {
            root.close()
            root.bar.run("xdg-terminal-exec btop")
          }
        }
      }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component SortButton: Button {
    foreground: root.bar.foreground
    fontFamily: root.bar.fontFamily
    fontSize: Style.font.caption
    verticalPadding: Style.space(2)
  }

  component Meter: Column {
    id: meter
    property string label: ""
    property string detail: ""
    property int value: -1

    width: parent.width
    spacing: Style.space(6)

    Item {
      width: parent.width
      implicitHeight: name.implicitHeight

      Label { id: name; text: meter.label; font.bold: true }
      Label {
        anchors.left: name.right
        anchors.leftMargin: Style.space(8)
        text: meter.detail
        opacity: 0.6
      }
      Label { anchors.right: parent.right; text: root.percent(meter.value); font.bold: true }
    }

    Rectangle {
      width: parent.width
      height: Style.space(6)
      radius: height / 2
      color: Qt.alpha(root.bar.foreground, 0.12)

      Rectangle {
        width: parent.width * Math.max(0, meter.value) / 100
        height: parent.height
        radius: parent.radius
        color: meter.value >= 90 ? Commons.Color.urgent : Commons.Color.accent
        Behavior on width { NumberAnimation { duration: Style.duration(300); easing.type: Easing.OutCubic } }
      }
    }
  }
}
