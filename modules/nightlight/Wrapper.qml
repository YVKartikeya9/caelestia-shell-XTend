pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState

    readonly property bool shouldBeActive:
        Boolean(screenState && screenState.nightlight)

    // Drives Regions.qml's click-through mask, same convention every sibling
    // panel wrapper uses (dashboard/session/sidebar/osd/utilities/launcher) -
    // without this the mask keeps blocking clicks over this panel's fixed
    // top-right footprint even while it's closed and invisible
    property real offsetScale: shouldBeActive ? 0 : 1

    Behavior on offsetScale {
        Anim {}
    }

	width: Math.min(450, parent.width * 0.8)
	height: Math.min(250, parent.height * 0.8)

    implicitWidth: 450
    implicitHeight: 250

    visible: false
    enabled: false

    opacity: 0
    scale: 0.96

    property real slideX: 24
    property real slideY: -80

    transform: Translate {
        x: root.slideX
        y: root.slideY
    }

    states: [
        State {
            name: "active"
            when: root.shouldBeActive

            PropertyChanges {
                target: root

                visible: true
                enabled: true

                opacity: 1
                scale: 1

                slideX: 0
                slideY: 0
            }
        },

        State {
            name: "inactive"
            when: !root.shouldBeActive

            PropertyChanges {
                target: root

                visible: false
                enabled: false

                opacity: 0
                scale: 0.96

                slideX: 24
                slideY: -80
            }
        }
    ]

    transitions: [
        Transition {
            from: "inactive"
            to: "active"

            NumberAnimation {
                properties: "opacity,scale,slideX,slideY"
                duration: 220
                easing.type: Easing.OutCubic
            }
        },

        Transition {
            from: "active"
            to: "inactive"

            NumberAnimation {
                properties: "opacity,scale,slideX,slideY"
                duration: 160
                easing.type: Easing.InCubic
            }
        }
    ]
    
    Shortcut {
		sequence: "Escape"
		enabled: root.shouldBeActive

		onActivated: {
		    if (root.shouldBeActive)
		        root.screenState.nightlight = false
		}
	}

    Loader {
        id: contentLoader

        anchors.fill: parent

        active: root.visible

        sourceComponent: Content {}
    }
}
