pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui as Ui

Column {
  id: form

  required property Commons.Translations catalog
  signal groupChosen(string group)
  signal cancelled()
  signal resultFocused(Item item)

  readonly property var colors: Commons.Color.popups
  readonly property var themeFont: Commons.Style.font
  readonly property string step: !city ? "city" : !street ? "street" : "building"
  property var city: null
  property var street: null
  property var result: null
  property bool failed: false
  spacing: Commons.Style.space(4)

  function search() {
    if (request.running || !query.text.trim()) return
    failed = false
    result = null
    const input = [step, query.text.trim()]
    if (city) input.push(String(city.id))
    if (street) input.push(String(street.id))
    request.payload = JSON.stringify(input)
    request.stdinEnabled = true
    request.running = true
  }

  function resetQuery() {
    query.clear()
    result = null
    failed = false
    query.forceActiveFocus()
  }

  Component.onCompleted: query.forceActiveFocus()

  component LookupButton: Ui.Button {
    foreground: form.colors.text
    focusable: true
    bordered: true
    leftAlign: true
  }

  Process {
    id: request
    property string payload: ""
    command: ["timeout", "15s", "python3", "-B", "./lookup.py"]
    onStarted: {
      request.write(request.payload)
      request.payload = ""
      request.stdinEnabled = false
    }
    workingDirectory: decodeURIComponent(Qt.resolvedUrl(".").toString().slice(7))
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          form.result = JSON.parse(text)
        } catch (_) {
          form.failed = true
        }
      }
    }
    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0 || exitStatus !== 0) form.failed = true
    }
  }

  Text {
    width: parent.width
    visible: form.city !== null
    textFormat: Text.PlainText
    text: form.street ? form.city.name + " · " + form.street.name : form.city ? form.city.label : ""
    color: form.colors.text
    font.family: form.themeFont.family
    font.pixelSize: form.themeFont.body
    wrapMode: Text.Wrap
  }

  Ui.TextField {
    id: query
    width: parent.width
    foreground: form.colors.text
    placeholderText: form.catalog.t("lookup." + form.step)
    Accessible.name: placeholderText
    maximumLength: form.street ? 32 : 120
    readOnly: request.running
    onAccepted: form.search()
    onTextEdited: {
      form.result = null
      form.failed = false
    }
  }

  Row {
    spacing: form.spacing

    LookupButton {
      text: form.catalog.t("lookup.search")
      enabled: !request.running && query.text.trim() !== ""
      onClicked: form.search()
    }

    LookupButton {
      text: form.catalog.t("lookup.back")
      enabled: !request.running
      onClicked: {
        if (form.street) {
          form.street = null
        } else if (form.city) {
          form.city = null
        } else {
          form.cancelled()
          return
        }
        form.resetQuery()
      }
    }
  }

  Text {
    width: parent.width
    visible: text !== ""
    textFormat: Text.PlainText
    color: form.colors.text
    font.family: form.themeFont.family
    font.pixelSize: form.themeFont.bodySmall
    wrapMode: Text.WordWrap
    text: {
      if (request.running) return form.catalog.t("lookup.loading")
      if (form.failed) return form.catalog.t("lookup.error")
      if (!form.result) return ""
      if (!form.result.options.length)
        return form.catalog.t(form.street ? "lookup.noGroup" : "lookup.noMatches")
      if (form.result.limited) return form.catalog.t("lookup.refine")
      if (form.street && form.result.options.length > 1) return form.catalog.t("lookup.multiple")
      return ""
    }
  }

  Repeater {
    model: form.result && !form.failed && !request.running ? form.result.options : []
    LookupButton {
      id: option
      required property var modelData
      width: form.width
      text: form.street ? form.catalog.t("lookup.useGroup").arg(modelData) : modelData.label
      onActiveFocusChanged: if (activeFocus) form.resultFocused(option)
      onClicked: {
        if (form.street) {
          form.groupChosen(modelData)
        } else {
          if (form.city) form.street = modelData
          else form.city = modelData
          form.resetQuery()
        }
      }
    }
  }
}
