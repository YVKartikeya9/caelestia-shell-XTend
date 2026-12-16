import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// Fan mode and speeds for game mode (see services/Fans.qml)
StyledRect {
    id: root

    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    ColumnLayout {
        id: layout

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            StyledRect {
                implicitWidth: implicitHeight
                implicitHeight: icon.implicitHeight + Tokens.padding.large

                radius: Tokens.rounding.full
                color: Fans.mode === "auto" ? Colours.palette.m3secondaryContainer : Colours.palette.m3secondary

                MaterialIcon {
                    id: icon

                    anchors.centerIn: parent
                    text: "mode_fan"
                    color: Fans.mode === "auto" ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSecondary
                    fontStyle: Tokens.font.icon.large
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Fans")
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: !Fans.available ? qsTr("No supported fan controller found")
                        : !Fans.writable ? qsTr("No permission to set fans (udev rule missing)")
                        : qsTr("CPU %1 rpm · GPU %2 rpm").arg(Fans.cpuRpm).arg(Fans.gpuRpm)
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            enabled: Fans.available && Fans.writable

            Repeater {
                model: [
                    { mode: "auto", label: qsTr("Auto") },
                    { mode: "max", label: qsTr("Max") },
                    { mode: "custom", label: qsTr("Custom") }
                ]

                TextButton {
                    required property var modelData

                    Layout.fillWidth: true
                    type: Fans.mode === modelData.mode ? TextButton.Filled : TextButton.Tonal
                    text: modelData.label
                    onClicked: Fans.setMode(modelData.mode)
                }
            }
        }

        Repeater {
            model: Fans.mode === "custom" ? [
                { label: qsTr("CPU fan"), cpu: true },
                { label: qsTr("GPU fan"), cpu: false }
            ] : []

            RowLayout {
                id: sliderRow

                required property var modelData
                readonly property int percent: modelData.cpu ? Fans.cpuPercent : Fans.gpuPercent

                Layout.fillWidth: true
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.preferredWidth: implicitWidth
                    text: sliderRow.modelData.label
                    font: Tokens.font.body.small
                }

                StyledSlider {
                    Layout.fillWidth: true
                    implicitHeight: Tokens.padding.large * 2

                    from: Fans.minPercent
                    to: 100
                    value: sliderRow.percent
                    // StyledSlider reports its position (0-1), not a value in from..to
                    onInteraction: pos => {
                        const p = Fans.minPercent + pos * (100 - Fans.minPercent);
                        if (sliderRow.modelData.cpu)
                            Fans.setCustom(p, Fans.gpuPercent);
                        else
                            Fans.setCustom(Fans.cpuPercent, p);
                    }
                }

                StyledText {
                    Layout.preferredWidth: pctMetrics.width
                    horizontalAlignment: Text.AlignRight
                    text: `${sliderRow.percent}%`
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small

                    TextMetrics {
                        id: pctMetrics

                        text: "100%"
                        font: Tokens.font.body.small
                    }
                }
            }
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
