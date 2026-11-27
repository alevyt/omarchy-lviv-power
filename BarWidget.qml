import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "levan.lviv-power"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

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
    color: Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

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

  BarIconButton {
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

  KeyboardPanel {
    id: panel
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.opened
    focusTarget: loadedContent
    contentWidth: fittedContentWidth(Style.space(390))
    contentHeight: fittedContentHeight(loadedContentHeight)

    content: PanelKeyCatcher {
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
          spacing: Style.space(8)

          Label {
            text: strings.t("title")
            font.pixelSize: Style.font.title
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
              required property var modelData
              width: body.width
              spacing: Style.space(4)

              Label {
                text: modelData.date
                font.bold: true
              }

              Label {
                visible: modelData.published !== ""
                text: strings.t("published").arg(modelData.published)
                font.pixelSize: Style.font.bodySmall
              }

              Repeater {
                model: modelData.rows
                delegate: Row {
                  required property var modelData
                  width: body.width
                  spacing: Style.space(8)

                  Label {
                    width: Style.space(83)
                    text: strings.t("group").arg(modelData.group)
                  }

                  Label {
                    width: parent.width - Style.space(91)
                    wrapMode: Text.WordWrap
                    text: modelData.status === "clear" || modelData.status === "unknown"
                      ? strings.t(modelData.status) : modelData.status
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
