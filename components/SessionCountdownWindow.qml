pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components.containers
import qs.services

// The session countdown when unlocked (the lock screen shows its own copy):
// an overlay on every screen where only the dialog takes clicks
Scope {
    LazyLoader {
        active: SessionCountdown.active

        Variants {
            model: Screens.screens

            StyledWindow {
                id: win

                required property ShellScreen modelData

                screen: modelData
                name: "session-countdown"
                color: "transparent"
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
                mask: Region {
                    item: dialog
                }

                anchors.top: true
                anchors.bottom: true
                anchors.left: true
                anchors.right: true

                SessionCountdownDialog {
                    id: dialog

                    anchors.centerIn: parent
                }
            }
        }
    }
}
