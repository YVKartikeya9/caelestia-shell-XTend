import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// "Restarting in 10" with Cancel / "Restart now" (and Esc to cancel), in
// caelestia's style: translucent surface, wavy progress ring (as in the media
// card) around the countdown. Shown on the lock screen and, when unlocked, in
// SessionCountdownWindow (both XTend).
StyledRect {
    id: root

    readonly property int ringSize: 168
    // The lock screen's copy: unlocking (which closes it) cancels a countdown
    // started from the lock screen, since you're back
    property bool cancelOnClose: false

    // Wide enough for the title at its longest ("... in 10 seconds"), so it
    // doesn't change width as the seconds tick down
    implicitWidth: Math.max(460, titleMetrics.width + Tokens.padding.large * 5)
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 4

    visible: opacity > 0
    opacity: SessionCountdown.active ? 1 : 0
    scale: SessionCountdown.active ? 1 : 0.85

    radius: Tokens.rounding.extraLarge * 1.5
    color: Colours.tPalette.m3surfaceContainer

    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        blurMax: 24
        shadowColor: Qt.alpha(Colours.palette.m3shadow, 0.7)
    }

    TextMetrics {
        id: titleMetrics

        font: Tokens.font.headline.medium
        text: qsTr("%1 in %2 seconds").arg(SessionCountdown.title).arg(SessionCountdown.seconds)
    }

    // Esc cancels, without taking keyboard focus away from anything
    Shortcut {
        sequence: "Esc"
        enabled: SessionCountdown.active && root.visible
        onActivated: SessionCountdown.cancel()
    }

    ColumnLayout {
        id: layout

        anchors.centerIn: parent
        width: parent.width - Tokens.padding.large * 4
        spacing: Tokens.spacing.large

        // Countdown ring with the seconds left in the middle
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: root.ringSize
            implicitHeight: root.ringSize

            CircularProgress {
                anchors.fill: parent

                value: SessionCountdown.remaining / SessionCountdown.seconds
                fgColour: Colours.palette.m3primary
                bgColour: Colours.palette.m3secondaryContainer
                strokeWidth: Tokens.padding.small + 2
                wavy: true
                waveFrequency: 10
                waveDuration: 2000

                Behavior on value {
                    Anim {
                        duration: 1000
                        easing.type: Easing.Linear
                    }
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: SessionCountdown.icon
                    color: Colours.palette.m3primary
                    fontStyle: Tokens.font.icon.large
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: SessionCountdown.remaining
                    font: Tokens.font.headline.builders.large.scale(1.6).weight(Font.Medium).build()
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("%1 in %2 seconds").arg(SessionCountdown.title).arg(SessionCountdown.remaining)
            font: Tokens.font.headline.medium
            wrapMode: Text.WordWrap // safety net if a title is still too long
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: -Tokens.spacing.medium
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Unsaved work in open apps will be lost")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.medium
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            spacing: Tokens.spacing.medium

            IconTextButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                type: TextButton.Tonal
                icon: "close"
                text: qsTr("Cancel")
                onClicked: SessionCountdown.cancel()
            }

            IconTextButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                type: TextButton.Filled
                icon: SessionCountdown.icon
                text: SessionCountdown.nowLabel
                onClicked: SessionCountdown.runNow()
            }
        }
    }

    Component.onDestruction: {
        if (cancelOnClose && SessionCountdown.active && SessionCountdown.fromLock)
            SessionCountdown.cancel();
    }

    Behavior on opacity {
        Anim {}
    }

    Behavior on scale {
        Anim {}
    }
}
