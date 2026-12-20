pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import "Timeline.js" as Timeline
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui as Ui
import "." as Plugin

Ui.BarWidget {
  id: root
  moduleName: "levan.lviv-power"
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  readonly property var popupColors: Commons.Color.popups
  readonly property var themeFont: Commons.Style.font

  property bool opened: false
  property bool failed: false
  property var schedule: null
  readonly property bool popoutSwitchClosing: panel.popoutSwitchClosing

  function open() {
    if (opened) return
    opened = true
    clock.running = true
    refresh()
  }

  function refresh() {
    if (!fetch.running) {
      failed = false
      fetch.running = true
    }
  }

  property string today: ""
  property int minute: 0
  Process {
    id: clock
    command: ["env", "TZ=Europe/Kyiv", "date", "+%F %H:%M"]
    stdout: StdioCollector {
      onStreamFinished: {
        const parts = text.trim().split(" ")
        if (parts.length !== 2) return
        if (root.today && root.today !== parts[0]) root.refresh()
        root.today = parts[0]
        root.minute = Timeline.minutes(parts[1])
      }
    }
  }
  Timer {
    interval: 10000
    running: root.opened
    repeat: true
    onTriggered: clock.running = true
  }

  function close() { opened = false }

  function closeForPopoutSwitch() {
    panel.popoutSwitchClosing = true
    close()
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.popupColors.text
    font.family: root.themeFont.family
    font.pixelSize: root.themeFont.body
  }

  component GroupButton: Ui.Button {
    foreground: root.popupColors.text
    focusable: true
    bordered: true
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: fetch
    workingDirectory: decodeURIComponent(Qt.resolvedUrl(".").toString().slice(7))
    command: ["timeout", "15s", "python3", "./fetch.py"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.schedule = JSON.parse(text)
        } catch (_) {
          root.failed = true
        }
      }
    }
    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0 || exitStatus !== 0) root.failed = true
    }
  }

  Ui.BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰌵"
    tooltipText: strings.t("title")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) {
        if (root.opened) root.close()
        else root.open()
      }
    }
  }

  Ui.KeyboardPanel {
    id: panel
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.opened
    focusTarget: loadedContent
    contentWidth: fittedContentWidth(Commons.Style.space(root.schedule && root.schedule.days.length > 1 ? 720 : 460))
    contentHeight: fittedContentHeight(loadedContentHeight)

    content: FocusScope {
      id: panelContent
      property bool choosingGroup: false
      property bool lookingUpAddress: false
      anchors.fill: parent
      implicitHeight: body.implicitHeight

      function chooseGroup(group) {
        Plugin.Preferences.group = group
        choosingGroup = false
        closeLookup()
      }

      function closeLookup() {
        lookingUpAddress = false
        scheduleScroll.contentY = 0
        groupControl.forceActiveFocus()
      }

      Keys.onEscapePressed: {
        if (lookingUpAddress) {
          closeLookup()
        } else if (choosingGroup) {
          choosingGroup = false
          groupControl.forceActiveFocus()
        } else {
          root.close()
        }
      }

      Flickable {
        id: scheduleScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: body
          width: parent.width
          spacing: Commons.Style.space(8)

          readonly property string today: root.today || (root.schedule ? root.schedule.today : "")
          readonly property var days: root.schedule ? root.schedule.days.filter(d => d.date >= today) : []
          readonly property var current: days.find(d => d.date === today) || null
          readonly property var tomorrow: days.find(d => d.date > today) || null
          readonly property var selectedRow: current ? current.rows.find(r => r.group === Plugin.Preferences.group) : null
          readonly property var slot: selectedRow ? Timeline.nextWindow(selectedRow.status, root.minute) : null
          readonly property bool underway: !!slot && slot.start <= root.minute
          function duration(n) {
            return strings.t("duration").arg(Math.floor(n / 60)).arg(n % 60)
          }

          Item {
            width: parent.width
            height: refreshButton.height
            Label {
              anchors.verticalCenter: parent.verticalCenter
              text: "󰌵  " + strings.t("title")
              font.pixelSize: root.themeFont.title
              font.bold: true
            }
            GroupButton {
              id: refreshButton
              anchors.right: parent.right
              text: "󰑐"
              bordered: false
              enabled: !fetch.running
              Accessible.name: strings.t("refresh")
              onClicked: root.refresh()
            }
          }

          Rectangle {
            width: parent.width
            height: summary.implicitHeight + Commons.Style.space(16)
            radius: Commons.Style.cornerRadius
            color: Qt.alpha(root.popupColors.text, 0.07)
            Column {
              id: summary
              x: Commons.Style.space(10)
              y: Commons.Style.space(8)
              width: parent.width - 2*x
              spacing: Commons.Style.space(4)
              GroupButton {
                id: groupControl
                focus: true
                width: parent.width
                leftAlign: true
                bordered: false
                horizontalPadding: 0
                text: (Plugin.Preferences.group === "" ? strings.t("chooseGroup")
                  : strings.t("group").arg(Plugin.Preferences.group)) + "  ▾"
                onClicked: {
                  if (panelContent.lookingUpAddress) panelContent.closeLookup()
                  else panelContent.choosingGroup = !panelContent.choosingGroup
                }
              }
              Label {
                width: parent.width
                wrapMode: Text.WordWrap
                visible: text !== "" && !panelContent.choosingGroup
                font.bold: true
                font.pixelSize: root.themeFont.title
                text: {
                  if (!body.current) return ""
                  if (!body.selectedRow) return body.current.rows.every(r => r.status === "clear") ? strings.t("detail").arg(strings.t("today")).arg(strings.t("allClear")) : ""
                  if (!body.slot) return strings.t("detail").arg(strings.t("today")).arg(strings.t(["unknown","clear"].includes(body.selectedRow.status) ? body.selectedRow.status : "done"))
                  return strings.t(body.underway ? "ends" : "next").arg(body.duration((body.underway ? body.slot.end : body.slot.start) - root.minute))
                }
              }
              Label {
                visible: !!body.slot && !panelContent.choosingGroup
                color: Commons.Color.urgent
                font.bold: true
                text: body.slot ? strings.t("detail").arg(body.slot.range).arg(body.duration(body.slot.end - body.slot.start)) : ""
              }
            }
          }

          GroupButton {
            visible: panelContent.choosingGroup && !panelContent.lookingUpAddress
            width: parent.width
            leftAlign: true
            text: strings.t("lookup.open")
            onClicked: panelContent.lookingUpAddress = true
          }

          Loader {
            width: parent.width
            active: root.opened && panelContent.lookingUpAddress
            visible: active
            sourceComponent: Plugin.AddressLookup {
              catalog: strings
              onGroupChosen: function(group) { panelContent.chooseGroup(group) }
              onCancelled: panelContent.closeLookup()
              onStepChanged: scheduleScroll.contentY = 0
              onResultFocused: function(item) {
                const y = item.mapToItem(scheduleScroll.contentItem, 0, 0).y
                if (y < scheduleScroll.contentY) scheduleScroll.contentY = y
                else if (y + item.height > scheduleScroll.contentY + scheduleScroll.height)
                  scheduleScroll.contentY = y + item.height - scheduleScroll.height
              }
            }
          }

          Grid {
            id: groupPicker
            visible: panelContent.choosingGroup && !panelContent.lookingUpAddress
            width: parent.width
            columns: 4
            spacing: Commons.Style.space(4)

            Repeater {
              model: Plugin.Preferences.groups
              GroupButton {
                required property string modelData
                width: (groupPicker.width - groupPicker.spacing * (groupPicker.columns - 1)) / groupPicker.columns
                text: modelData
                horizontalPadding: Commons.Style.space(4)
                selected: Plugin.Preferences.group === modelData
                onClicked: panelContent.chooseGroup(modelData)
              }
            }
          }

          GroupButton {
            visible: groupPicker.visible && Plugin.Preferences.group !== ""
            width: parent.width
            leftAlign: true
            text: strings.t("clearGroup")
            onClicked: panelContent.chooseGroup("")
          }

          Label {
            width: parent.width
            wrapMode: Text.WordWrap
            visible: text !== ""
            text: {
              if (root.failed) return strings.t(root.schedule && root.schedule.days.length ? "cached" : "error")
              if (fetch.running) return strings.t("loading")
              if (!body.days.length) return strings.t("empty")
              if (!body.current) return strings.t("noToday")
              return ""
            }
          }

          Column {
            id: timeline
            visible: !panelContent.choosingGroup && body.days.length > 0
            width: body.width
            spacing: Commons.Style.space(8)
            readonly property int gutter: Commons.Style.space(48)
            readonly property int edge: Commons.Style.space(12)
            readonly property real dayWidth: (width - gutter - edge) / Math.max(1, body.days.length)
            readonly property color track: Qt.alpha(root.popupColors.text, 0.26)

            Row {
              width: parent.width
              Repeater {
                model: body.days
                delegate: Column {
                  id: chart
                  required property int index
                  width: leftInset + span + (last ? timeline.edge : 0)
                  readonly property bool last: index === body.days.length - 1
                  required property var modelData
                  readonly property bool future: modelData.date !== body.today
                  spacing: Commons.Style.space(4)
                  readonly property int leftInset: index === 0 ? timeline.gutter : 0
                  readonly property real span: timeline.dayWidth
                  readonly property int rowSize: Math.max(root.themeFont.body + 8, Commons.Style.space(22))
                  readonly property color track: timeline.track

                  Rectangle { width: parent.width; height: 1; color: chart.track }
                  Column {
                    x: chart.leftInset
                    width: chart.span
                    Label {
                      anchors.horizontalCenter: parent.horizontalCenter
                      text: strings.t(chart.future ? "tomorrow" : "today")
                      font.bold: true
                      color: chart.future ? Commons.Color.accent : root.popupColors.text
                    }
                    Label {
                      width: parent.width
                      horizontalAlignment: Text.AlignHCenter
                      elide: Text.ElideRight
                      text: chart.modelData.published ? strings.t("published").arg(chart.modelData.published) : strings.t("kyiv")
                      font.pixelSize: root.themeFont.bodySmall
                      opacity: 0.8
                    }
                  }

                  Item {
                    width: parent.width
                    height: chart.rowSize + rows.height
                    Repeater {
                      model: chart.last ? ["00","06","12","18","24"] : ["00","06","12","18"]
                      delegate: Item {
                        required property int index
                        required property string modelData
                        x: chart.leftInset + chart.span * index / 4
                        height: chart.rowSize + rows.height
                        Label {
                          anchors.horizontalCenter: parent.horizontalCenter
                          text: parent.modelData
                          font.pixelSize: root.themeFont.bodySmall
                        }
                        Rectangle {
                          y: chart.rowSize
                          width: 1
                          height: rows.height
                          color: chart.track
                        }
                      }
                    }
                    Column {
                      id: rows
                      y: chart.rowSize
                      width: parent.width
                      Repeater {
                        model: chart.modelData.rows
                        delegate: Rectangle {
                          id: band
                          required property var modelData
                          readonly property bool selected: modelData.group === Plugin.Preferences.group
                          readonly property bool unknown: modelData.status === "unknown"
                          width: chart.width
                          height: chart.rowSize
                          color: Qt.alpha(Commons.Color.accent, selected ? 0.21 : hover.hovered ? 0.09 : 0)
                          Label {
                            visible: chart.index === 0
                            x: Commons.Style.space(4)
                            anchors.verticalCenter: parent.verticalCenter
                            font.bold: band.selected
                            color: band.selected ? Commons.Color.accent : root.popupColors.text
                            text: band.modelData.group
                          }
                          Rectangle {
                            id: trackBar
                            x: chart.leftInset
                            width: chart.span
                            height: Math.round(band.height * 0.44)
                            anchors.verticalCenter: parent.verticalCenter
                            color: band.unknown ? "transparent" : chart.track
                            clip: true
                            Repeater {
                              model: band.unknown ? Math.ceil(chart.span / 7) : 0
                              Rectangle {
                                required property int index
                                x: index * 7
                                width: 2
                                height: trackBar.height
                                rotation: 30
                                color: chart.track
                              }
                            }
                            Repeater {
                              model: Timeline.intervals(band.modelData.status)
                              Rectangle {
                                required property var modelData
                                x: chart.span * modelData.start / 1440
                                width: chart.span * (modelData.end - modelData.start) / 1440
                                height: trackBar.height
                                color: Commons.Color.urgent
                                opacity: !chart.future && modelData.end <= root.minute ? 0.48 : 1
                              }
                            }
                          }
                          HoverHandler { id: hover }
                          Controls.ToolTip.visible: hover.hovered
                          Controls.ToolTip.delay: 150
                          Controls.ToolTip.text: strings.t("detail").arg(strings.t(chart.future ? "tomorrow" : "today") + " · " + strings.t("group").arg(modelData.group))
                            .arg(unknown || modelData.status === "clear" ? strings.t(modelData.status) : modelData.status)
                        }
                      }
                    }
                    Rectangle {
                      visible: chart.index > 0
                      y: chart.rowSize
                      height: rows.height
                      width: 2
                      color: Commons.Color.accent
                      opacity: 0.75
                    }
                    Rectangle {
                      visible: !chart.future
                      x: chart.leftInset + chart.span * root.minute / 1440
                      y: chart.rowSize
                      width: 2
                      height: rows.height
                      color: Commons.Color.accent
                      Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -height / 2
                        text: "▼"
                        font.pixelSize: root.themeFont.bodySmall
                        color: Commons.Color.accent
                      }
                    }
                  }

                }
              }
            }

            Row {
              spacing: Commons.Style.space(8)
              Rectangle {
                width: height
                height: root.themeFont.bodySmall
                anchors.verticalCenter: parent.verticalCenter
                color: timeline.track
              }
              Label { text: strings.t("available"); font.pixelSize: root.themeFont.bodySmall }
              Rectangle {
                width: height
                height: root.themeFont.bodySmall
                anchors.verticalCenter: parent.verticalCenter
                color: Commons.Color.urgent
              }
              Label { text: strings.t("outage"); font.pixelSize: root.themeFont.bodySmall }
            }
          }
        }
      }
    }
  }
}
