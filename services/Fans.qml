pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils

// Fan control for HP OMEN/Victus laptops (hp-wmi hwmon device "hp"):
// pwm1_enable 2 = HP's automatic curve, 0 = both fans at max, 1 = manual
// (pwm1 = CPU fan, pwm2 = GPU fan, 0-255). The driver keeps manual mode
// alive past the firmware's 2-minute fallback.
//
// Fans only leave HP's automatic curve while game mode is on: turning game
// mode on applies the saved mode, turning it off (or starting the shell with
// it off) always returns to "auto". `gameMode` is set by caelestia's game
// mode service (an XTend edit). Writing needs the udev rule XTend installs
// (/etc/udev/rules.d/90-caelestia-fans.rules), which makes these three files
// writable for your user's group.
Singleton {
    id: root

    // Set by caelestia's game mode service
    property bool gameMode: false
    readonly property bool active: gameMode
    property string hwmonPath: ""
    readonly property bool available: hwmonPath.length > 0
    property bool writable: false

    // Saved choice for game mode: "auto" | "max" | "custom"; custom speeds in %
    property string mode: "max"
    property int cpuPercent: 70
    property int gpuPercent: 70
    readonly property int minPercent: 30

    property int cpuRpm: 0
    // Cards showing the rpm register here, so it's read while they exist
    property int viewers: 0
    property int gpuRpm: 0

    function setMode(m: string): void {
        if (!["auto", "max", "custom"].includes(m))
            return;
        root.mode = m;
        root.save();
        root.apply();
    }

    function setCustom(cpu: int, gpu: int): void {
        root.cpuPercent = Math.max(root.minPercent, Math.min(100, Math.round(cpu)));
        root.gpuPercent = Math.max(root.minPercent, Math.min(100, Math.round(gpu)));
        root.save();
        if (root.mode === "custom")
            applyDebounce.restart(); // sliders fire continuously while dragging
    }

    function apply(): void {
        if (!root.available || !root.writable)
            return;
        const m = root.active ? root.mode : "auto";
        const toPwm = p => String(Math.round(p * 255 / 100));
        // Values go in as separate arguments, never spliced into the script
        if (m === "custom")
            writeProc.command = ["sh", "-c", 'printf 1 > "$1/pwm1_enable" && printf %s "$2" > "$1/pwm1" && printf %s "$3" > "$1/pwm2"', "sh", root.hwmonPath, toPwm(root.cpuPercent), toPwm(root.gpuPercent)];
        else
            writeProc.command = ["sh", "-c", 'printf %s "$2" > "$1/pwm1_enable"', "sh", root.hwmonPath, m === "max" ? "0" : "2"];
        writeProc.running = true;
    }

    function save(): void {
        stateFile.setText(JSON.stringify({
            mode: root.mode,
            cpuPercent: root.cpuPercent,
            gpuPercent: root.gpuPercent
        }) + "\n");
    }

    onActiveChanged: apply()

    Timer {
        id: applyDebounce

        interval: 300
        onTriggered: root.apply()
    }

    // Live rpm, only while game mode is on or a fan card is showing it
    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: (root.active || root.viewers > 0) && root.available
        onTriggered: {
            fan1.reload();
            fan2.reload();
        }
    }

    FileView {
        id: fan1

        path: root.available ? `${root.hwmonPath}/fan1_input` : ""
        printErrors: false
        onLoaded: root.cpuRpm = parseInt(text()) || 0
    }

    FileView {
        id: fan2

        path: root.available ? `${root.hwmonPath}/fan2_input` : ""
        printErrors: false
        onLoaded: root.gpuRpm = parseInt(text()) || 0
    }

    FileView {
        id: stateFile

        path: `${Paths.state}/fans.json`
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(text());
                if (["auto", "max", "custom"].includes(s.mode))
                    root.mode = s.mode;
                if (s.cpuPercent)
                    root.cpuPercent = Math.max(root.minPercent, Math.min(100, s.cpuPercent));
                if (s.gpuPercent)
                    root.gpuPercent = Math.max(root.minPercent, Math.min(100, s.gpuPercent));
            } catch (e) {}
        }
    }

    // Find the HP fan device by name (the hwmonN number can change between boots)
    Process {
        running: true
        command: ["sh", "-c", 'for d in /sys/class/hwmon/hwmon*; do [ "$(cat "$d/name" 2>/dev/null)" = hp ] && [ -e "$d/pwm1_enable" ] && { echo "$d"; [ -w "$d/pwm1_enable" ] && echo writable; break; }; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n").filter(l => l.length > 0);
                root.hwmonPath = lines[0] ?? "";
                root.writable = lines[1] === "writable";
                root.apply(); // game mode off at start -> back to HP's auto curve
            }
        }
    }

    Process {
        id: writeProc

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    console.warn("Fans: couldn't set fan mode:", text.trim());
            }
        }
    }

    IpcHandler {
        function getMode(): string {
            return root.mode;
        }

        function setMode(mode: string): void {
            root.setMode(mode);
        }

        function rpm(): string {
            return `${root.cpuRpm} ${root.gpuRpm}`;
        }

        target: "fans"
    }
}
