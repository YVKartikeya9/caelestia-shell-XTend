pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils

// Night light via hyprsunset, controlled with `hyprctl hyprsunset`.
//
// hyprsunset is started detached from the shell, so a shell restart never
// takes it down: the new shell finds the same instance and keeps using it.
// (It used to be a child of the shell. On restart, the new shell would find
// the old instance still answering for a moment, decide nothing needed
// starting, and then watch it die with the old shell - which broke night
// light on every second restart.)
//
// Your last temperature and on/off choice are saved to
// ~/.local/state/caelestia/nightlight.json and restored at startup. Game mode
// switching night light off or back on isn't saved as your choice.
//
// Every change goes through sync(), which tells hyprsunset the current state.
// If hyprsunset doesn't answer (never started, or it crashed, e.g. along with
// Hyprland), a fresh one is started and the state is applied again.
Singleton {
    id: root

    property alias enabled: props.enabled
    property alias temperature: props.temperature

    // Whether hyprsunset answered the last command
    property bool processRunning: false

    // Your saved on/off choice (automatic changes don't touch it)
    property bool wanted: true
    property bool loaded: false

    property bool syncAgain: false
    property int startAttempts: 0
    readonly property int maxStartAttempts: 3

    function applyTemperature(): void {
        root.sync();
    }

    function setTemperature(value): void {
        props.temperature = value;
        props.enabled = true;
        root.wanted = true;
        root.save();
        root.sync();
    }

    // `remember` is false for automatic changes (e.g. XTend's game mode), so
    // they aren't saved as your choice
    function turnOff(remember = true): void {
        props.enabled = false;
        if (remember) {
            root.wanted = false;
            root.save();
        }
        root.sync();
    }

    function turnOn(remember = true): void {
        props.enabled = true;
        if (remember) {
            root.wanted = true;
            root.save();
        }
        root.sync();
    }

    function save(): void {
        if (root.loaded)
            stateFile.setText(JSON.stringify({ enabled: root.wanted, temperature: props.temperature }) + "\n");
    }

    // Startup, once the saved choice is read (or there's none yet): your choice
    function init(): void {
        if (root.loaded)
            return;
        root.loaded = true;
        props.enabled = root.wanted;
        root.sync();
    }

    // Tell hyprsunset the current state; if a command is already in flight,
    // send the latest state again once it's done
    function sync(): void {
        if (ctlProc.running || startProc.running || startWait.running) {
            root.syncAgain = true;
            return;
        }
        ctlProc.command = props.enabled
            ? ["hyprctl", "hyprsunset", "temperature", String(props.temperature)]
            : ["hyprctl", "hyprsunset", "identity"];
        ctlProc.running = true;
    }

    // Start a fresh, detached hyprsunset. A process left without a working
    // control socket (e.g. from a previous Hyprland session) is cleared first,
    // or hyprsunset's single-instance check would refuse to start.
    function start(): void {
        if (root.startAttempts >= root.maxStartAttempts) {
            console.warn("NightLight: hyprsunset didn't start after", root.maxStartAttempts, "attempts");
            return;
        }
        root.startAttempts++;
        startProc.running = true;
    }

    Process {
        id: ctlProc

        onExited: code => { // qmllint disable signal-handler-parameters
            root.processRunning = code === 0;
            if (code === 0)
                root.startAttempts = 0;
            else if (props.enabled) {
                root.syncAgain = false; // the fresh instance starts at the current temperature
                root.start();
                return;
            }
            if (root.syncAgain) {
                root.syncAgain = false;
                root.sync();
            }
        }
    }

    Process {
        id: startProc

        command: ["pkill", "-x", "hyprsunset"]

        onExited: () => {
            Quickshell.execDetached(["hyprsunset", "--temperature", String(props.temperature)]);
            startWait.restart();
        }
    }

    // Give hyprsunset a moment to open its socket, then check it answers
    // (and apply anything that changed meanwhile)
    Timer {
        id: startWait

        interval: 600
        onTriggered: root.sync()
    }

    // Self-check while on: notices if hyprsunset died on its own (it would
    // otherwise only be noticed at the next night light change)
    Timer {
        interval: 20000
        repeat: true
        running: props.enabled
        onTriggered: root.sync()
    }

    PersistentProperties {
        id: props

        property bool enabled: false
        property int temperature: 4000

        reloadableId: "nightLight"
    }

    FileView {
        id: stateFile

        path: `${Paths.state}/nightlight.json`
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(text());
                if (typeof s.enabled === "boolean")
                    root.wanted = s.enabled;
                if (Number.isInteger(s.temperature) && s.temperature >= 1000 && s.temperature <= 20000)
                    props.temperature = s.temperature;
            } catch (e) {}
            root.init();
        }
        onLoadFailed: root.init() // no saved choice yet: on, at 4000 K
    }

    IpcHandler {
        function isEnabled(): bool {
            return props.enabled;
        }

        function setTemperature(value: int): void {
            root.setTemperature(value);
        }

        function enable(): void {
            root.turnOn();
        }

        function disable(): void {
            root.turnOff();
        }

        function togglePopup(): void {
            const s = ShellState.forActive();
            if (s)
                s.nightlight = !s.nightlight;
        }

        target: "nightLight"
    }
}
