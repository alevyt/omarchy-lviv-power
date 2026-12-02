pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui as Ui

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
    if (!fetch.running) {
      failed = false
      fetch.running = true
    }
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
    contentWidth: fittedContentWidth(Commons.Style.space(390))
    contentHeight: fittedContentHeight(loadedContentHeight)

    content: Ui.PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: body.implicitHeight
      onCloseRequested: root.close()

      Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: body
          width: parent.width
          spacing: Commons.Style.space(8)

          Label {
            text: strings.t("title")
            font.pixelSize: root.themeFont.title
            font.bold: true
          }

          Label {
            width: parent.width
            wrapMode: Text.WordWrap
            visible: text !== ""
            text: {
              if (root.failed) return strings.t(root.schedule && root.schedule.days.length ? "cached" : "error")
              if (fetch.running) return strings.t("loading")
              if (!root.schedule || !root.schedule.days.length) return strings.t("empty")
              if (root.schedule.days[0].date !== root.schedule.today) return strings.t("noToday")
              return ""
            }
          }

          Repeater {
            model: root.schedule ? root.schedule.days : []
            delegate: Column {
              id: day
              required property var modelData
              width: body.width
              spacing: Commons.Style.space(4)

              Label {
                text: day.modelData.date
                font.bold: true
              }

              Label {
                visible: day.modelData.published !== ""
                text: strings.t("published").arg(day.modelData.published)
                font.pixelSize: root.themeFont.bodySmall
              }

              Repeater {
                model: day.modelData.rows
                delegate: Row {
                  id: groupRow
                  required property var modelData
                  width: body.width
                  spacing: Commons.Style.space(8)

                  Label {
                    width: Commons.Style.space(83)
                    text: strings.t("group").arg(groupRow.modelData.group)
                  }

                  Label {
                    width: parent.width - Commons.Style.space(91)
                    wrapMode: Text.WordWrap
                    text: groupRow.modelData.status === "clear" || groupRow.modelData.status === "unknown"
                      ? strings.t(groupRow.modelData.status) : groupRow.modelData.status
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
