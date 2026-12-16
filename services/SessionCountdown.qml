pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Services
import qs.components

// A 10-second grace period before logout/shutdown/hibernate/reboot, like
// KDE's: the session menu and the lock screen's power buttons (XTend edits)
// start a countdown here instead of acting immediately, so an accidental
// click can be cancelled. SessionCountdownDialog shows it (on the lock screen,
// and otherwise in SessionCountdownWindow, created here); Cancel, Esc or
// "now" end it.
Singleton {
    id: root

    readonly property int seconds: 10

    property bool active: false
    property string action: "" // logout | shutdown | hibernate | reboot
    property string icon: ""
    property list<string> command: []
    property bool fromLock: false
    property int remaining: 0

    readonly property var verbs: ({
            logout: qsTr("Logging out"),
            shutdown: qsTr("Shutting down"),
            hibernate: qsTr("Hibernating"),
            reboot: qsTr("Restarting")
        })
    readonly property var nowLabels: ({
            logout: qsTr("Log out now"),
            shutdown: qsTr("Shut down now"),
            hibernate: qsTr("Hibernate now"),
            reboot: qsTr("Restart now")
        })
    readonly property string title: verbs[action] ?? qsTr("Ending session")
    readonly property string nowLabel: nowLabels[action] ?? qsTr("Now")

    // Which action a session command is, from the session config (the
    // buttons' commands and icons can be customised)
    function actionFor(commands: var, command: var): string {
        const cmd = String(command);
        return ["logout", "shutdown", "hibernate", "reboot"].find(a => String(commands?.[a] ?? "") === cmd) ?? "";
    }

    // Starting again (even for another action) restarts the countdown
    function start(action: string, icon: string, command: list<string>, fromLock: bool): void {
        root.action = action;
        root.icon = icon;
        root.command = command;
        root.fromLock = fromLock;
        root.remaining = root.seconds;
        root.active = true;
        tick.restart();
    }

    function cancel(): void {
        tick.stop();
        root.active = false;
    }

    function runNow(): void {
        if (!root.active)
            return;
        const cmd = root.command;
        root.cancel();
        if (!SessionManager.exec(cmd))
            Quickshell.execDetached(cmd);
    }

    Timer {
        id: tick

        interval: 1000
        repeat: true
        onTriggered: {
            root.remaining--;
            if (root.remaining <= 0)
                root.runNow();
        }
    }

    SessionCountdownWindow {}

    IpcHandler {
        function cancel(): void {
            root.cancel();
        }

        function isActive(): bool {
            return root.active;
        }

        function remaining(): int {
            return root.remaining;
        }

        target: "sessionCountdown"
    }
}
