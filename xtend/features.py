"""What each XTend feature adds to a caelestia shell (v2.5.0).

`files` are copied from this repo as-is (they're new to caelestia). `ops` are
anchored edits to caelestia's own files (see engine.py). Hidden features are
shared building blocks, pulled in by `requires` and removed with their last
dependent.
"""

from dataclasses import dataclass, field
from pathlib import Path

from .engine import Either, Insert, Replace

BLOCKS = Path(__file__).resolve().parent / "blocks"


@dataclass
class Feature:
    name: str
    title: str
    summary: str
    files: list = field(default_factory=list)
    ops: list = field(default_factory=list)
    requires: list = field(default_factory=list)
    packages: list = field(default_factory=list)  # official repos
    aur: list = field(default_factory=list)
    default: bool = True
    hidden: bool = False
    notes: list = field(default_factory=list)
    # Optional keybind: (combo, mods, key, description, (kind, action), keyword),
    # kind "global" or "exec". Added to the user's Hyprland config if the key is
    # free; a bind whose description or command contains keyword counts as the
    # same job and is left alone.
    bind: tuple = None


CW = "modules/drawers/ContentWindow.qml"
PANELS = "modules/drawers/Panels.qml"
REGIONS = "modules/drawers/Regions.qml"
STATE = "components/ScreenState.qml"
APPLIST = "modules/launcher/AppList.qml"
LAUNCHER = "modules/launcher/Content.qml"
UTILITIES = "modules/utilities/Content.qml"

# Upstream anchors shared by several features (each feature inserts its own lines)
A_STATE = "    property bool sidebar"
A_PANEL_IMPORTS = "import qs.modules.utilities.toasts as Toasts"
A_PANEL_ALIASES = "    readonly property alias sidebar: sidebar"
A_PANEL_ITEMS = "    Toasts.Toasts {"
A_REGIONS = "    component R: Region {"
A_GRAB = "            if (!conf.dashboard.showOnHover && s.dashboard && conf.dashboard.enabled)"
A_CLOSE = "            root.screenState.dashboard = false;"
A_STATE_FOR_TEXT = "    function stateForText(text: string): string {"
A_RESULTS_DEFAULT = "        default:\n            return Apps.search(text);"
A_LAST_STATE = "                root.delegate: variantItem\n            }\n        }"
A_COMPONENTS = "    Connections {\n        function onTextChanged() {"
A_ACCEPT = "                } else if (text.startsWith(GlobalConfig.launcher.actionPrefix)) {"
A_HINTS = "            // xtend:launcher-hints"


def region(name):
    return f"""    R {{
        panel: root.panels.{name}
        width: panel.width * (1 - root.panels.{name}.offsetScale)
        height: panel.height * (1 - root.panels.{name}.offsetScale)
    }}
"""


def grab(state):
    return f"""            if (s.{state})
                return true;"""


def has_hp_fans():
    """An HP OMEN/Victus fan controller (hp-wmi hwmon "hp" with pwm1_enable)."""
    for d in Path("/sys/class/hwmon").glob("hwmon*"):
        try:
            if (d / "name").read_text().strip() == "hp" and (d / "pwm1_enable").exists():
                return True
        except OSError:
            pass
    return False


FEATURES = [
    Feature(
        name="secrets",
        title="Secrets",
        summary="Reads settings and keys from ~/.config/caelestia/.env",
        files=["services/Secrets.qml"],
        hidden=True,
    ),
    Feature(
        name="launcher-hints",
        title="Launcher hints",
        summary="Lets features add their prefixes to the launcher's placeholder text",
        hidden=True,
        ops=[
            Replace(
                LAUNCHER,
                '        placeholderText: Tr.tr("Type \\"%1\\" for commands").arg(GlobalConfig.launcher.actionPrefix)',
                '        placeholderText: {\n'
                '            const hints = [Tr.tr("Type \\"%1\\" for commands").arg(GlobalConfig.launcher.actionPrefix)];\n'
                '            // xtend:launcher-hints\n'
                '            return hints.join(", ");\n'
                '        }',
                marker="            // xtend:launcher-hints\n",
            ),
        ],
    ),
    Feature(
        name="hotspot",
        title="Wi-Fi hotspot + QR code",
        summary="Hotspot toggle, connected devices and a QR code in the network popout",
        requires=["secrets"],
        files=[
            "services/Hotspot.qml",
            "modules/hotspotqr/Content.qml",
            "modules/hotspotqr/Wrapper.qml",
            "assets/hotspot-toggle.sh",
        ],
        # create_ap needs dnsmasq and iptables to share the connection
        packages=["qrencode", "dnsmasq", "iptables"],
        aur=["create_ap"],
        default=False,
        notes=[
            "The hotspot's root part runs through /usr/local/bin/caelestia-hotspot, the only "
            "command allowed without a password (start/stop); see the README.",
        ],
        ops=[
            Insert(STATE, A_STATE, "    property bool hotspotQr"),
            # Services load at startup from ServiceLoader.qml (2.5.0) or shell.qml (newer)
            Insert(("modules/ServiceLoader.qml", "shell.qml"), "        Brightness;", "        Hotspot;"),
            Insert(PANELS, A_PANEL_IMPORTS, "import qs.modules.hotspotqr as HotspotQr"),
            Insert(PANELS, A_PANEL_ALIASES, "    readonly property alias hotspotQr: hotspotQr"),
            Insert(PANELS, A_PANEL_ITEMS, """    HotspotQr.Wrapper {
        id: hotspotQr

        screenState: root.screenState

        anchors.centerIn: parent

        z: 100
    }
""", where="before"),
            Insert(REGIONS, A_REGIONS, region("hotspotQr"), where="before"),
            Insert(CW, A_GRAB, grab("hotspotQr"), where="before"),
            Insert(CW, A_CLOSE, "            root.screenState.hotspotQr = false;"),
            Insert("modules/bar/popouts/Network.qml", "import Caelestia.Config", "import Quickshell.Services.Pam", where="before"),
            Insert("modules/bar/popouts/Network.qml", "    property bool showPasswordDialog: false", """
    // "" | "auth" | "edit" - editing the hotspot password is gated behind
    // re-entering your own login password via the same PAM service the lock
    // screen uses, not just a plain click
    property string hotspotEditStage: ""
    property bool hotspotAuthFailed: false
    property bool hotspotPasswordFailed: false

    Component.onCompleted: Hotspot.refreshStatus(() => {})"""),
            Insert("modules/bar/popouts/Network.qml", "    Connections {\n        function onActiveChanged(): void {",
                   (BLOCKS / "hotspot" / "network-section.qml").read_text(), where="before"),
        ],
    ),
    Feature(
        name="cheatsheet",
        title="Keybind cheatsheet",
        summary="Searchable list of your Hyprland keybinds (Super + /)",
        files=[
            "modules/cheatsheet/Content.qml",
            "modules/cheatsheet/Wrapper.qml",
            "scripts/describe-keybinds.py",
            "scripts/keybind-descriptions.json",
        ],
        ops=[
            Insert(STATE, A_STATE, "    property bool cheatsheet"),
            # modules/Shortcuts.qml (2.5.0) moved to daemons/Shortcuts.qml upstream
            Insert(("modules/Shortcuts.qml", "daemons/Shortcuts.qml"), "    IpcHandler {\n        function toggle(drawer: string): void {", """    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "cheatsheet"
        description: "Toggle cheatsheet"
        onPressed: {
            if (root.hasFullscreen)
                return;
            const screenState = ShellState.forActive();
            screenState.cheatsheet = !screenState.cheatsheet;
        }
    }
""", where="before"),
            Insert(PANELS, A_PANEL_IMPORTS, "import qs.modules.cheatsheet as Cheatsheet"),
            Insert(PANELS, A_PANEL_ALIASES, "    readonly property alias cheatsheet: cheatsheet"),
            Insert(PANELS, A_PANEL_ITEMS, """    Cheatsheet.Wrapper {
        id: cheatsheet

        screenState: root.screenState

        anchors.centerIn: parent
    }
""", where="before"),
            Insert(REGIONS, A_REGIONS, region("cheatsheet"), where="before"),
            Replace(CW, "screenState.launcher || screenState.session ? WlrKeyboardFocus.OnDemand",
                    "screenState.launcher || screenState.session || screenState.cheatsheet /* xtend:cheatsheet */ ? WlrKeyboardFocus.OnDemand"),
            Insert(CW, A_GRAB, grab("cheatsheet"), where="before"),
            Insert(CW, A_CLOSE, "            root.screenState.cheatsheet = false;"),
        ],
    ),
    Feature(
        name="filesearch",
        title="Launcher file search",
        summary='Find files and folders in your home folder by typing "<" in the launcher',
        requires=["launcher-hints"],
        files=["modules/launcher/services/Files.qml"],
        packages=["plocate", "fd"],
        ops=[
            Insert(APPLIST, "import Caelestia.Config", "import Caelestia.I18n"),
            Insert(APPLIST, A_STATE_FOR_TEXT, """        if (text.startsWith("<"))
            return "find";
"""),
            Insert(APPLIST, A_RESULTS_DEFAULT, """        case "find":
            Files.search(text.slice(1));
            if (Files.searching && Files.results.length === 0)
                return [{ icon: "search", name: Tr.tr("Searching…"), desc: "", onClicked: () => {} }];
            return Files.results;""", where="before"),
            Replace(APPLIST, "        values: root.resultsForText(root.displayText)\n",
                    "        values: {\n            void Files.results; // xtend:filesearch - re-evaluate as async results arrive\n"
                    "            return root.resultsForText(root.displayText);\n        }\n"),
            Insert(APPLIST, "            Schemes.reload();", """        if (state !== "find")
            Files.reset();"""),
            Insert(APPLIST, A_LAST_STATE, """        State {
            name: "find"

            PropertyChanges {
                root.delegate: findItem
            }
        }""", inline=True, prefix=","),
            Insert(APPLIST, A_COMPONENTS, """    Component {
        id: findItem

        ActionItem {
            list: root
        }
    }
""", where="before"),
            Insert(LAUNCHER, A_HINTS, '            hints.push(Tr.tr("\\"<\\" to find files"));'),
            Insert(LAUNCHER, A_ACCEPT, """                } else if (text.startsWith("<")) {
                    currentItem.modelData.onClicked(list.currentList);""", where="before"),
            # Result rows: highlight the match and add an "open folder" button
            Insert("modules/launcher/items/ActionItem.qml", "    required property var list", """
    readonly property bool hasSecondary:
        Boolean(root.modelData?.secondaryIcon && root.modelData?.onSecondaryClicked)

    function escapeHtml(text: string): string {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    // Bolds the portion of text that matched the search query, if the model
    // provided one (only file search results do this right now)
    function highlighted(text: string, query: string): string {
        if (!query)
            return root.escapeHtml(text);

        const lower = text.toLowerCase();
        const q = query.toLowerCase();
        const idx = lower.indexOf(q);
        if (idx === -1) {
            // Fuzzy (in-order) match: bold each matched character
            let out = "";
            let qi = 0;
            for (let i = 0; i < text.length; i++) {
                const ch = root.escapeHtml(text[i]);
                if (qi < q.length && lower[i] === q[qi]) {
                    out += `<b>${ch}</b>`;
                    qi++;
                } else {
                    out += ch;
                }
            }
            return qi === q.length ? out : root.escapeHtml(text);
        }

        const pre = root.escapeHtml(text.slice(0, idx));
        const match = root.escapeHtml(text.slice(idx, idx + query.length));
        const post = root.escapeHtml(text.slice(idx + query.length));
        return `${pre}<b>${match}</b>${post}`;
    }"""),
            Replace("modules/launcher/items/ActionItem.qml",
                    "            implicitWidth: parent.width - icon.width\n",
                    "            implicitWidth: parent.width - icon.width - (root.hasSecondary ? secondaryButton.width + Tokens.spacing.medium : 0) // xtend:filesearch\n"),
            Replace("modules/launcher/items/ActionItem.qml",
                    '                text: root.modelData?.name ?? ""\n                font: Tokens.font.body.medium\n',
                    '                // xtend:filesearch\n'
                    '                textFormat: root.modelData?.query ? Text.StyledText : Text.PlainText\n'
                    '                text: root.modelData?.query ? root.highlighted(root.modelData?.name ?? "", root.modelData.query) : (root.modelData?.name ?? "")\n'
                    '                font: Tokens.font.body.medium\n\n'
                    '                elide: Text.ElideRight\n'
                    '                width: parent.width\n'
                    '                // xtend:filesearch end\n'),
            Replace("modules/launcher/items/ActionItem.qml",
                    "                elide: Text.ElideRight\n                width: root.width - icon.width - Tokens.rounding.extraLargeIncreased\n",
                    "                elide: Text.ElideMiddle // xtend:filesearch\n                width: parent.width // xtend:filesearch\n"),
            Insert("modules/launcher/items/ActionItem.qml", "                anchors.top: name.bottom\n            }\n        }", """
        Item {
            id: secondaryButton

            visible: root.hasSecondary
            width: visible ? Tokens.sizes.launcher.itemHeight * 0.6 : 0
            height: width

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            StateLayer {
                radius: Tokens.rounding.large
                onClicked: root.modelData?.onSecondaryClicked(root.list)
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: root.modelData?.secondaryIcon ?? ""
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            }
        }"""),
        ],
    ),
    Feature(
        name="google",
        title="Google search + Exa AI preview",
        summary='Search Google by typing "?" in the launcher; optional AI answer preview with an Exa API key',
        requires=["secrets", "launcher-hints"],
        files=["modules/launcher/items/GoogleItem.qml", "modules/launcher/services/ExaCache.qml"],
        notes=[
            "The AI preview only runs if EXA_API_KEY is set in ~/.config/caelestia/.env. "
            "When it is, what you type after \"?\" is sent to api.exa.ai.",
        ],
        ops=[
            Insert(APPLIST, A_STATE_FOR_TEXT, """        if (text.startsWith("?"))
            return "google";
"""),
            Insert(APPLIST, A_RESULTS_DEFAULT, """        case "google":
            return [0]; // single delegate; GoogleItem reads the query itself""", where="before"),
            Replace(APPLIST,
                    "    implicitHeight: (Tokens.sizes.launcher.itemHeight + spacing) * Math.min(Config.launcher.maxShown, count) - spacing\n",
                    "    // xtend:google - GoogleItem grows to fit its preview, so size from the current item\n"
                    "    implicitHeight: ((currentItem?.implicitHeight ?? Tokens.sizes.launcher.itemHeight) + spacing) * Math.min(Config.launcher.maxShown, count) - spacing\n"),
            Insert(APPLIST, A_LAST_STATE, """        State {
            name: "google"

            PropertyChanges {
                root.delegate: googleItem
            }
        }""", inline=True, prefix=","),
            Insert(APPLIST, A_COMPONENTS, """    Component {
        id: googleItem

        GoogleItem {
            list: root
        }
    }
""", where="before"),
            Insert(LAUNCHER, A_HINTS, '            hints.push(Tr.tr("\\"?\\" to search"));'),
            Insert(LAUNCHER, A_ACCEPT, """                } else if (text.startsWith("?")) {
                    currentItem.onClicked();""", where="before"),
        ],
    ),
    Feature(
        name="nightlight",
        title="Night light",
        summary="Warm screen at night (hyprsunset) with a temperature popup; remembers your setting",
        files=[
            "services/NightLight.qml",
            "modules/nightlight/Content.qml",
            "modules/nightlight/Wrapper.qml",
        ],
        packages=["hyprsunset"],
        bind=("SUPER + ALT + N", "SUPER ALT", "n", "Utilities: Night light popup",
              ("exec", "caelestia shell nightLight togglePopup"), "night"),
        ops=[
            Insert(STATE, A_STATE, "    property bool nightlight"),
            # Loaded at startup so night light comes back on at login
            Insert(("modules/ServiceLoader.qml", "shell.qml"), "        Brightness;", "        NightLight;"),
            Insert(PANELS, A_PANEL_IMPORTS, "import qs.modules.nightlight as NightLightPanel"),
            Insert(PANELS, A_PANEL_ALIASES, "    readonly property alias nightlight: nightLight"),
            Insert(PANELS, A_PANEL_ITEMS, """    NightLightPanel.Wrapper {
        id: nightLight

        screenState: root.screenState

        anchors.top: parent.top
        anchors.right: parent.right

        anchors.topMargin: 20
        anchors.rightMargin: 20

        z: 100
    }
""", where="before"),
            Insert(REGIONS, A_REGIONS, region("nightlight"), where="before"),
            Insert(CW, A_GRAB, grab("nightlight"), where="before"),
            Insert(CW, A_CLOSE, "            root.screenState.nightlight = false;"),
        ],
    ),
    Feature(
        name="gamemode",
        title="Game mode extras",
        summary="Game mode also switches to the performance power profile, pauses night light and idle locking, and tells gamemoded",
        files=["services/GameModeExtras.qml"],
        notes=["Install `gamemode` (Feral's GameMode) to have gamemoded's optimisations applied too."],
        bind=("SUPER + G", "SUPER", "g", "Utilities: Toggle game mode",
              ("exec", "caelestia shell gameMode toggle"), "game"),
        ops=[
            # The game mode service creates the extras (2.5: a singleton in
            # services/, 2.6: a daemon whose state is RuntimeState.gameMode)
            Either((
                Insert("services/GameMode.qml", "    IpcHandler {",
                       "    GameModeExtras {\n        active: props.enabled\n    }\n", where="before"),
                Insert("daemons/GameMode.qml", "    IpcHandler {",
                       "    GameModeExtras {\n        active: RuntimeState.gameMode\n    }\n", where="before"),
            )),
            # No idle lock, screen off or sleep during game mode
            Either((
                Insert("modules/IdleMonitors.qml", "    readonly property bool enabled: {",
                       "        if (GameMode.enabled)\n            return false;"),
                Insert("daemons/IdleMonitors.qml", "        if (RuntimeState.inhibitIdle)\n            return false;",
                       "        if (RuntimeState.gameMode)\n            return false;"),
            )),
            Replace(("services/GameMode.qml", "daemons/GameMode.qml"),
                    'Tr.tr("Disabled Hyprland animations, blur, gaps and shadows"), "gamepad");',
                    'Tr.tr("Performance profile, effects off"), "gamepad"); // xtend:gamemode'),
            Replace(("services/GameMode.qml", "daemons/GameMode.qml"),
                    'Tr.tr("Hyprland settings restored"), "gamepad");',
                    'Tr.tr("Settings and power profile restored"), "gamepad"); // xtend:gamemode'),
        ],
    ),
    Feature(
        name="fans",
        title="Fan control (HP OMEN/Victus)",
        summary="Fan mode (auto, max or custom speeds) while game mode is on, and fan speeds on the dashboard",
        files=[
            "services/Fans.qml",
            "modules/utilities/cards/FanControl.qml",
            "modules/dashboard/performance/FanCard.qml",
        ],
        default=has_hp_fans(),
        notes=["Only for HP OMEN/Victus laptops (hp-wmi). Fans leave HP's automatic curve only while game mode is on."],
        ops=[
            Insert(("modules/ServiceLoader.qml", "shell.qml"), "        Brightness;", "        Fans;"),
            # Game mode tells the fans (2.5: services/GameMode.qml, 2.6: daemons/)
            Either((
                Insert("services/GameMode.qml", "    IpcHandler {",
                       '    Binding {\n        target: Fans\n        property: "gameMode"\n        value: props.enabled\n    }\n', where="before"),
                Insert("daemons/GameMode.qml", "    IpcHandler {",
                       '    Binding {\n        target: Fans\n        property: "gameMode"\n        value: RuntimeState.gameMode\n    }\n', where="before"),
            )),
            # Dashboard: fan speeds between the CPU and GPU cards
            Insert("modules/dashboard/Performance.qml",
                   "                        ServiceRef {\n                            service: Cpu\n                        }\n                    }\n                }",
                   "                Loader {\n                    Layout.fillHeight: true\n                    active: Fans.available\n                    visible: active\n\n                    sourceComponent: FanCard {}\n                }"),
            # Utilities: the fan mode card, while game mode is on
            Insert(UTILITIES, "import Caelestia.Config", "import qs.services"),
            Replace(UTILITIES,
                    "    readonly property int enabledCards: (idleInhibit.active ? 1 : 0) + (record.active ? 1 : 0) + (toggles.active ? 1 : 0)\n",
                    "    readonly property int enabledCards: (idleInhibit.active ? 1 : 0) + (record.active ? 1 : 0) + (toggles.active ? 1 : 0) + (fanControl.active ? 1 : 0) // xtend:fans\n"),
            Replace(UTILITIES,
                    "    readonly property real nonAnimHeight: ((idleInhibit.item as IdleInhibit)?.nonAnimHeight ?? 0) + ((record.item as Record)?.nonAnimHeight ?? 0) + ((toggles.item as Toggles)?.implicitHeight ?? 0) + layout.spacing * Math.max(0, enabledCards - 1)\n",
                    "    readonly property real nonAnimHeight: ((idleInhibit.item as IdleInhibit)?.nonAnimHeight ?? 0) + ((record.item as Record)?.nonAnimHeight ?? 0) + ((toggles.item as Toggles)?.implicitHeight ?? 0) + ((fanControl.item as FanControl)?.implicitHeight ?? 0) + layout.spacing * Math.max(0, enabledCards - 1) // xtend:fans\n"),
            Insert(UTILITIES, "                popouts: root.popouts\n            }\n        }",
                   "        Loader {\n            id: fanControl\n\n            Layout.fillWidth: true\n            active: Fans.active && Fans.available\n            visible: active\n\n            sourceComponent: FanControl {}\n        }"),
        ],
    ),
    Feature(
        name="countdown",
        title="Session countdown",
        summary="10-second countdown with Cancel before logout, shutdown, hibernate or restart",
        files=[
            "services/SessionCountdown.qml",
            "components/SessionCountdownDialog.qml",
            "components/SessionCountdownWindow.qml",
        ],
        ops=[
            Replace("modules/session/Content.qml", '        function exec(): void {\n            if (!SessionManager.exec(command))\n                Quickshell.execDetached(command);\n        }',
                    '        function exec(): void {\n            // xtend:countdown\n            SessionCountdown.start(SessionCountdown.actionFor(Config.session.commands, command), icon, command, false);\n            root.screenState.session = false;\n            // xtend:countdown end\n        }',
                    marker="SessionCountdown.start("),
            # The lock screen's power buttons (caelestia 2.6 and later)
            Either((
                Replace("modules/lock/Resources.qml", '        function exec(): void {\n            if (!SessionManager.exec(command))\n                Quickshell.execDetached(command);\n        }',
                        '        function exec(): void {\n            // xtend:countdown\n            SessionCountdown.start(SessionCountdown.actionFor(Config.session.commands, command), icon, command, true);\n            // xtend:countdown end\n        }',
                        marker="SessionCountdown.start("),
            ), optional=True),
            Insert("modules/lock/LockSurface.qml",
                   "            lock: root\n            opacity: 0\n            scale: 0\n        }\n    }",
                   "    SessionCountdownDialog {\n        anchors.centerIn: parent\n        z: 10\n        cancelOnClose: true\n    }"),
        ],
    ),
    Feature(
        name="wallpaper-idle",
        title="Video wallpaper on an empty desktop only",
        summary="A video wallpaper plays only while no window covers the desktop, and pauses otherwise",
        files=["modules/background/WallpaperIdle.qml"],
        notes=["Needs caelestia 2.6 or later (video wallpapers); skipped on 2.5."],
        ops=[
            # caelestia 2.6 and later: video wallpapers pause on fullscreen windows;
            # this pauses them whenever the desktop isn't empty
            Either((
                Replace("modules/background/Wallpaper.qml",
                        "        playing: {\n"
                        "            if (SessionManager.locked)\n"
                        "                return false;\n"
                        "\n"
                        "            const mon = Hypr.monitorFor(root.screen);\n"
                        "            return !Hypr.hasFullscreenWindowOnWs(mon?.activeWorkspace) && !Hypr.hasFullscreenWindowOnWs(Hypr.specialWorkspaceFor(mon));\n"
                        "        }\n"
                        "    }\n",
                        "        playing: !SessionManager.locked && idle.playing // xtend:wallpaper-idle\n"
                        "    }\n"
                        "\n"
                        "    // xtend:wallpaper-idle\n"
                        "    WallpaperIdle {\n"
                        "        id: idle\n"
                        "\n"
                        "        screen: root.screen\n"
                        "    }\n"
                        "    // xtend:wallpaper-idle end\n"),
            ), optional=True),
        ],
    ),
]

BY_NAME = {f.name: f for f in FEATURES}


def resolve(names):
    """Selected features plus everything they require, in definition order."""
    want = set()

    def add(n):
        if n not in want:
            want.add(n)
            for r in BY_NAME[n].requires:
                add(r)

    for n in names:
        add(n)
    return [f for f in FEATURES if f.name in want]
