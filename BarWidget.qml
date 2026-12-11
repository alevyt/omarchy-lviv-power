pragma ComponentBehavior: Bound

import QtQuick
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
    contentWidth: fittedContentWidth(Commons.Style.space(390))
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

          Label {
            text: strings.t("title")
            font.pixelSize: root.themeFont.title
            font.bold: true
          }

          GroupButton {
            id: groupControl
            focus: true
            width: parent.width
            leftAlign: true
            text: Plugin.Preferences.group === "" ? strings.t("chooseGroup")
              : strings.t("yourGroup").arg(Plugin.Preferences.group)
            onClicked: {
              if (panelContent.lookingUpAddress) panelContent.closeLookup()
              else panelContent.choosingGroup = !panelContent.choosingGroup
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
                delegate: Rectangle {
                  id: groupRow
                  required property var modelData
                  readonly property bool highlighted: modelData.group === Plugin.Preferences.group
                  readonly property bool noOutages: modelData.status === "clear"
                  readonly property int inset: Commons.Style.space(6)
                  width: body.width
                  height: details.implicitHeight + inset
                  radius: Commons.Style.cornerRadius
                  color: {
                    if (noOutages) return Qt.rgba(0.20, 0.70, 0.35, 0.22)
                    if (highlighted) return Commons.Style.selectedFillFor(root.popupColors.text, Commons.Color.accent)
                    return "transparent"
                  }
                  border.width: highlighted && noOutages ? 1 : 0
                  border.color: Commons.Color.accent

                  Row {
                    id: details
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: groupRow.inset
                    anchors.rightMargin: groupRow.inset
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Commons.Style.space(8)

                    Label {
                      id: groupLabel
                      width: Commons.Style.space(83)
                      font.bold: groupRow.highlighted
                      text: strings.t("group").arg(groupRow.modelData.group)
                    }

                    Label {
                      width: parent.width - groupLabel.width - details.spacing
                      font.bold: groupRow.highlighted
                      wrapMode: Text.WordWrap
                      text: groupRow.noOutages || groupRow.modelData.status === "unknown"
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
}
