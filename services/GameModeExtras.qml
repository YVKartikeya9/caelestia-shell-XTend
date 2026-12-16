import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.utils

// XTend's additions to caelestia's game mode, created inside its game mode
// service with `active` bound to whether game mode is on. While it's on:
//  - the performance power profile (the previous one comes back afterwards)
//  - gamemoded (Feral's GameMode) is told, if installed, so its own
//    optimisations apply too
//  - night light is paused, if XTend's night light is installed (it can still
//    be turned back on by hand)
// Idle actions (lock, screen off, sleep) are skipped by an edit to
// caelestia's idle monitors.
//
// What was changed is saved to ~/.local/state/caelestia/gamemode.json, so a
// shell restart in the middle of game mode doesn't save "performance" as the
// profile to go back to, and game mode switched off while the shell was down
// is still undone.
Scope {
    id: root

    property bool active
    property bool ready: false

    // Saved state
    property bool applied: false
    property string previousProfile: "balanced"
    property bool nightLightWasOn: false

    // Set while waiting for night light to read its saved state at startup
    property bool nightLightPending: false
    property bool nightLightRecord: false

    readonly property var profileNames: ({
            [PowerProfile.PowerSaver]: "power-saver",
            [PowerProfile.Balanced]: "balanced",
            [PowerProfile.Performance]: "performance"
        })

    onActiveChanged: sync()

    function sync(): void {
        if (!ready)
            return;
        if (active && !applied)
            start();
        else if (active)
            resume();
        else if (applied)
            stop();
    }

    function start(): void {
        const current = profileNames[PowerProfiles.profile] ?? "balanced";
        // Never save "performance" as the profile to go back to
        previousProfile = current === "performance" ? "balanced" : current;
        if (PowerProfiles.hasPerformanceProfile && PowerProfiles.profile !== PowerProfile.Performance)
            PowerProfiles.profile = PowerProfile.Performance;
        registerProc.running = true;
        pauseNightLight(true);
        applied = true;
        save();
    }

    // Shell restarted during game mode: keep things as they are
    function resume(): void {
        registerProc.running = true;
        pauseNightLight(false);
    }

    function stop(): void {
        const back = previousProfile === "power-saver" ? PowerProfile.PowerSaver : PowerProfile.Balanced;
        if (PowerProfiles.profile !== back)
            PowerProfiles.profile = back;
        unregisterProc.running = true;
        const nl = nightLight();
        if (nl && nightLightWasOn && !nl.enabled)
            nl.turnOn(false);
        nightLightWasOn = false;
        applied = false;
        save();
    }

    // Night light is a separate XTend feature: only touch it if installed
    function nightLight(): var {
        return typeof NightLight === "undefined" ? null : NightLight; // qmllint disable unqualified
    }

    function pauseNightLight(record: bool): void {
        const nl = nightLight();
        if (!nl)
            return;
        // At startup, night light restores its saved choice once it has read
        // it: pause it after that, or it would just come back on
        if (!nl.loaded) {
            nightLightPending = true;
            nightLightRecord = record;
            return;
        }
        if (record) {
            nightLightWasOn = nl.enabled;
            save();
        }
        if (nl.enabled)
            nl.turnOff(false); // not saved as your choice
    }

    Connections {
        function onLoadedChanged(): void {
            if (root.nightLightPending) {
                root.nightLightPending = false;
                // After night light's startup has applied the saved choice
                Qt.callLater(() => {
                    if (root.active)
                        root.pauseNightLight(root.nightLightRecord);
                });
            }
        }

        target: root.nightLight()
    }

    function save(): void {
        stateFile.setText(JSON.stringify({
            applied: root.applied,
            previousProfile: root.previousProfile,
            nightLightWasOn: root.nightLightWasOn
        }) + "\n");
    }

    function load(text: string): void {
        try {
            const s = JSON.parse(text);
            if (typeof s.applied === "boolean")
                root.applied = s.applied;
            if (["power-saver", "balanced"].includes(s.previousProfile))
                root.previousProfile = s.previousProfile;
            if (typeof s.nightLightWasOn === "boolean")
                root.nightLightWasOn = s.nightLightWasOn;
        } catch (e) {}
    }

    // gamemoded keeps track of the processes registered with it, so register
    // the shell itself ($PPID: sh's parent), which lives as long as game mode.
    // D-Bus starts gamemoded if needed; nothing happens if it isn't installed.
    Process {
        id: registerProc

        command: ["sh", "-c", "command -v gamemoded >/dev/null 2>&1 && dbus-send --session --print-reply --dest=com.feralinteractive.GameMode /com/feralinteractive/GameMode com.feralinteractive.GameMode.RegisterGame int32:$PPID >/dev/null 2>&1; true"]
    }

    Process {
        id: unregisterProc

        command: ["sh", "-c", "command -v gamemoded >/dev/null 2>&1 && dbus-send --session --print-reply --dest=com.feralinteractive.GameMode /com/feralinteractive/GameMode com.feralinteractive.GameMode.UnregisterGame int32:$PPID >/dev/null 2>&1; true"]
    }

    FileView {
        id: stateFile

        path: `${Paths.state}/gamemode.json`
        printErrors: false
        onLoaded: {
            root.load(text());
            root.ready = true;
            root.sync();
        }
        onLoadFailed: {
            root.ready = true;
            root.sync();
        }
    }
}
