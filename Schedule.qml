pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "Timeline.js" as Timeline
import "." as Plugin

Scope {
  id: service
  readonly property int refreshSeconds: 15 * 60
  readonly property int leadMinutes: 15
  readonly property string group: Plugin.Preferences.group
  property var schedule: null
  property bool failed: false
  property string today: ""
  property int minute: 0
  property double lastAttempt: 0
  property var sent: []
  readonly property bool busy: fetch.running
  readonly property var days: schedule ? schedule.days.filter(d => d.date >= today) : []
  readonly property var current: days.find(d => d.date === today) || null
  readonly property bool tomorrow: !!today && days.some(d => d.date > today)
  readonly property var row: current ? current.rows.find(r => r.group === group) : null
  readonly property bool unknown: !row || row.status === "unknown"
  readonly property var slot: today && group ? Timeline.nextWindow(days, today, group, minute) : null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function refresh() {
    if (fetch.running) return
    lastAttempt = Date.now()
    fetch.running = true
  }

  function checkReminder() {
    if (failed || busy || notification.running || !today) return
    const key = Timeline.reminderKey(slot, group, leadMinutes, sent)
    if (!key) return
    notification.pendingKey = key
    notification.command = ["notify-send", "--app-name=Lviv Power", "--",
      strings.t("detail").arg(strings.t("title")).arg(strings.t("group").arg(group)),
      strings.t("reminder").arg(slot.remaining).arg(slot.range)]
    notification.running = true
  }

  onGroupChanged: Qt.callLater(checkReminder)
  Component.onCompleted: clock.running = true

  Process {
    id: notification
    property string pendingKey: ""
    onExited: function(code, status) {
      if (code === 0 && status === 0)
        service.sent = service.sent.concat(pendingKey).slice(-64)
    }
  }

  // Align to the next Kyiv minute without relying on the desktop's timezone.
  Timer {
    id: tick
    interval: 60000
    onTriggered: clock.running = true
  }
  Process {
    id: clock
    command: ["env", "TZ=Europe/Kyiv", "date", "+%F %H:%M %S"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const parts = text.trim().split(" ")
        if (parts.length !== 3) return
        const rollover = service.today !== parts[0]
        service.today = parts[0]
        service.minute = Timeline.minutes(parts[1])
        tick.interval = (60 - Number(parts[2])) * 1000
        if (rollover || Date.now() - service.lastAttempt >= service.refreshSeconds * 1000)
          service.refresh()
        else service.checkReminder()
      }
    }
    onExited: tick.restart()
  }

  Process {
    id: fetch
    workingDirectory: decodeURIComponent(Qt.resolvedUrl(".").toString().slice(7))
    command: ["timeout", "15s", "python3", "-B", "./fetch.py"]
    stdout: StdioCollector { id: output; waitForEnd: true }
    onExited: function(code, status) {
      service.failed = code !== 0 || status !== 0
      if (service.failed) return
      try {
        service.schedule = JSON.parse(output.text)
        Qt.callLater(service.checkReminder)
      } catch (_) {
        service.failed = true
      }
    }
  }
}
