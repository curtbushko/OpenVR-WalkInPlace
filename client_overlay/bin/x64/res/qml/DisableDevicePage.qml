import QtQuick 2.7
import QtQuick.Controls 2.2
import QtQuick.Layouts 1.3
import pottedmeat7.walkinplace 1.0

MyStackViewPage {
    id: disableDevicePage
    name: "disableDevicePage"

    property var startTimer: function() { updateInfo() }
    function stopTimer() {}

    function updateInfo() {
        hmdVelocity.checked = WalkInPlaceTabController.getDisableHMD()
        hmdRotation.checked = WalkInPlaceTabController.getTrackHMDRot()
        controllerPace.refresh()
        controllerModel.refresh()
        trackerModel.refresh()
        trackerPace.refresh()
    }

    Timer {
        interval: 1000
        repeat: true
        running: disableDevicePage.visible
        onTriggered: disableDevicePage.updateInfo()
    }

    content: ColumnLayout {
        spacing: 12
        RowLayout {
            MyPushButton {
                text: "Back"
                Layout.preferredWidth: 140
                onClicked: {
                    mainView.stopTimer()
                    mainView.pop()
                }
            }
            MyText {
                text: "Tracked Devices"
                font.pointSize: 24
            }
        }
        MyText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "For SlimeVR walking, select LEFT FOOT and RIGHT FOOT in both tracker groups. "
                  + "Leave waist, chest and knees unselected. Save a profile on the main page after changes."
        }
        ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            ColumnLayout {
                width: scroll.availableWidth
                spacing: 12
                GroupBox {
                    title: "Headset checks"
                    Layout.fillWidth: true
                    label: MyText { text: "Headset checks" }
                    RowLayout {
                        MyToggleButton {
                            id: hmdVelocity
                            text: "Track HMD motion"
                            onClicked: WalkInPlaceTabController.setTrackHMDVel(checked)
                        }
                        MyToggleButton {
                            id: hmdRotation
                            text: "Track HMD rotation"
                            onClicked: WalkInPlaceTabController.setTrackHMDRot(checked)
                        }
                    }
                }
                DeviceSelectionGroup {
                    id: trackerModel
                    title: "Trackers compared to movement model"
                    deviceClass: 3
                    trackingMode: 1
                }
                DeviceSelectionGroup {
                    id: trackerPace
                    title: "Trackers for pace"
                    deviceClass: 3
                    trackingMode: 0
                }
                DeviceSelectionGroup {
                    id: controllerModel
                    title: "Controllers compared to movement model"
                    deviceClass: 2
                    trackingMode: 1
                }
                DeviceSelectionGroup {
                    id: controllerPace
                    title: "Controllers for pace"
                    deviceClass: 2
                    trackingMode: 0
                }
            }
        }
        Component.onCompleted: disableDevicePage.updateInfo()
    }
}
