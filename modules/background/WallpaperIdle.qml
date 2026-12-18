pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

// xtend:wallpaper-idle
// Says whether a video wallpaper should play on this screen: only while the
// desktop is empty. A tiled window always counts; a floating one only if it
// covers more than half the screen and sits near the middle. Pausing waits
// 300 ms so quick workspace flicks don't stutter the video; resuming is instant.
Item {
    id: root

    required property ShellScreen screen

    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property bool empty: {
        const mon = monitor;
        if (!mon)
            return true;
        return !busy(mon.activeWorkspace) && !busy(Hypr.specialWorkspaceFor(mon));
    }
    readonly property bool hasFloating: {
        const mon = monitor;
        if (!mon)
            return false;
        return [mon.activeWorkspace, Hypr.specialWorkspaceFor(mon)].some(ws => ws?.toplevels.values.some(t => shown(t) && t.lastIpcObject.floating));
    }

    property bool playing: true

    function shown(t: HyprlandToplevel): bool {
        const ipc = t?.lastIpcObject;
        return !!ipc?.class && !!ipc.mapped && !ipc.hidden;
    }

    function blocks(t: HyprlandToplevel): bool {
        if (!shown(t))
            return false;
        const ipc = t.lastIpcObject;
        if (!ipc.floating)
            return true;

        // Monitor size in layout coordinates (what window positions use)
        const mon = monitor;
        const rotated = (mon.lastIpcObject?.transform ?? 0) % 2 === 1;
        const mw = (rotated ? mon.height : mon.width) / mon.scale;
        const mh = (rotated ? mon.width : mon.height) / mon.scale;
        const [x, y] = ipc.at ?? [0, 0];
        const [w, h] = ipc.size ?? [0, 0];
        if (w * h <= 0.5 * mw * mh)
            return false;

        const dx = Math.abs(x + w / 2 - (mon.x + mw / 2));
        const dy = Math.abs(y + h / 2 - (mon.y + mh / 2));
        return dx <= 0.15 * mw && dy <= 0.15 * mh;
    }

    function busy(ws: HyprlandWorkspace): bool {
        return ws?.toplevels.values.some(t => blocks(t)) ?? false;
    }

    onEmptyChanged: {
        if (empty) {
            pauseDelay.stop();
            playing = true;
        } else {
            pauseDelay.restart();
        }
    }
    Component.onCompleted: playing = empty

    Timer {
        id: pauseDelay

        interval: 300
        onTriggered: root.playing = root.empty
    }

    // Hyprland sends no event when a floating window is dragged or resized
    Timer {
        interval: 2000
        repeat: true
        running: root.hasFloating
        onTriggered: Hyprland.refreshToplevels()
    }
}
