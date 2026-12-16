pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    implicitWidth: 450
    implicitHeight: 250

    StyledRect {
        anchors.fill: parent

        color: Colours.tPalette.m3surfaceContainer
        border.color: Colours.palette.m3outlineVariant
        border.width: 1
        radius: 28

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    text: qsTr("Night Light")
                    font: Tokens.font.title.builders.medium.weight(Font.Medium).build()
                }

                Item {
                    Layout.fillWidth: true
                }

                StyledText {
                    text: NightLight.enabled
                        ? qsTr("%1K").arg(NightLight.temperature)
                        : qsTr("Off")
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            StyledText {
                text: qsTr("Colour temperature")
                color: Colours.palette.m3onSurfaceVariant
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                StyledText {
                    text: "2000K"
                    color: Colours.palette.m3onSurfaceVariant
                }

                StyledSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 16 * 3
                
                    value: NightLight.temperature
                    from: 2000
                    to: 6500
                    stepSize: 500
                
                    onInteraction: value => {
                        const temperature = 2000 + value * (6500 - 2000)
                        const stepped = Math.round(temperature / 500) * 500
                        NightLight.setTemperature(stepped)
                    }
                }

                StyledText {
                    text: "6500K"
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            IconTextButton {
                Layout.fillWidth: true

                text: NightLight.enabled
                    ? qsTr("Turn off")
                    : qsTr("Turn on")

                icon: NightLight.enabled
                    ? "light_mode"
                    : "dark_mode"

                inactiveColour: Colours.palette.m3primaryContainer
                inactiveOnColour: Colours.palette.m3onPrimaryContainer
                verticalPadding: 8

                onClicked: {
                    if (NightLight.enabled)
                        NightLight.turnOff()
                    else
                        NightLight.turnOn()
                }
            }
        }
    }
}
