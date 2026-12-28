import QtQuick 2.7
import QtQuick.Controls 2.0
import QtQuick.Layouts 1.3
import pottedmeat7.walkinplace 1.0

GroupBox {
    id: group
    property int deviceClass: 3
    property int trackingMode: 1
    property var choices: []
    property string selectionMessage: ""
    Layout.fillWidth: true

    background: Rectangle {
        color: myPalette.mid
        border.color: myPalette.mid
        radius: 1
    }
    label: MyText { text: group.title }

    function refresh() {
        var next = WalkInPlaceTabController.getDeviceChoices(deviceClass)
        if (JSON.stringify(next) !== JSON.stringify(choices)) {
            choices = next
        }
        for (var i = 0; i < buttons.count; ++i) {
            var button = buttons.itemAt(i)
            if (button) {
                button.checked = WalkInPlaceTabController.getDeviceEnabled(
                            deviceClass, button.classIndex, trackingMode)
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8
        GridLayout {
            columns: 3
            Layout.fillWidth: true
            Repeater {
                id: buttons
                model: group.choices
                delegate: MyToggleButton {
                    property int classIndex: modelData.classIndex
                    objectName: "deviceChoice_" + classIndex
                    text: modelData.label
                    Layout.fillWidth: true
                    Layout.preferredWidth: 380
                    checked: WalkInPlaceTabController.getDeviceEnabled(
                                 group.deviceClass, classIndex, group.trackingMode)
                    ToolTip.visible: hovered
                    ToolTip.text: modelData.serial
                    onClicked: {
                        var requested = checked
                        WalkInPlaceTabController.enableDevice(
                                    group.deviceClass, classIndex, requested, group.trackingMode)
                        var actual = WalkInPlaceTabController.getDeviceEnabled(
                                    group.deviceClass, classIndex, group.trackingMode)
                        group.selectionMessage = requested && !actual
                                ? "Two devices are already selected for this role. Uncheck one first."
                                : ""
                        group.refresh()
                    }
                }
            }
        }
        MyText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: group.choices.length === 0 ? "No devices detected in this class."
                  : group.selectionMessage !== "" ? group.selectionMessage
                  : "Select up to two devices for this role. Hover a name to see its serial."
        }
    }
    Component.onCompleted: refresh()
}
