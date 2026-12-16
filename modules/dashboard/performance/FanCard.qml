import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

// Fan speeds (services/Fans.qml): the OMEN's two fans, which HP's driver
// labels as the CPU-side and GPU-side fan
StyledRect {
    id: root

    readonly property int fastest: Math.max(Fans.cpuRpm, Fans.gpuRpm)

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.extraLarge

    implicitWidth: layout.implicitWidth + Tokens.padding.large * 2
    // No height of its own: it fills the row the CPU/GPU cards set, so it
    // never makes the dashboard taller
    implicitHeight: 0

    Component.onCompleted: Fans.viewers++
    Component.onDestruction: Fans.viewers--

    ColumnLayout {
        id: layout

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        MaterialIcon {
            id: fanIcon

            Layout.alignment: Qt.AlignHCenter
            text: "mode_fan"
            color: Fans.mode !== "auto" && Fans.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.large

            // Spins while the fans run, faster at higher rpm
            RotationAnimation on rotation {
                running: root.fastest > 0
                loops: Animation.Infinite
                from: 0
                to: 360
                duration: Math.max(400, 600000 / Math.max(root.fastest, 1))
            }
        }

        Repeater {
            model: [
                { label: qsTr("CPU"), cpu: true },
                { label: qsTr("GPU"), cpu: false }
            ]

            RowLayout {
                id: fanRow

                required property var modelData

                Layout.alignment: Qt.AlignHCenter
                spacing: Tokens.spacing.small

                StyledText {
                    text: fanRow.modelData.label
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }

                StyledText {
                    text: fanRow.modelData.cpu ? Fans.cpuRpm : Fans.gpuRpm
                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                }
            }
        }
    }
}
