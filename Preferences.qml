pragma Singleton

import QtCore
import QtQml

QtObject {
  readonly property var groups: [
    "1.1", "1.2", "2.1", "2.2", "3.1", "3.2",
    "4.1", "4.2", "5.1", "5.2", "6.1", "6.2"
  ]
  property alias group: saved.group

  property Settings storage: Settings {
    id: saved
    location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/levan.lviv-power.ini"
    category: "levan.lviv-power"
    property string group: ""
  }
}
