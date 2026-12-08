pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property string cliBin: "$HOME/.local/bin/wallpaper-kde"

    property string currentPath: ""
    property var wallpapers: []
    property string lastError: ""

    property string pendingPath: ""
    property string pendingAction: ""
    property bool applyInFlight: false

    readonly property bool busy: runner.busy

    readonly property string currentName: {
        if (!currentPath) {
            return "None";
        }
        for (let i = 0; i < wallpapers.length; i++) {
            if (wallpapers[i].path === currentPath) {
                return wallpapers[i].name;
            }
        }
        const packMatch = currentPath.match(/\/wallpapers\/([^/]+)\/contents\//);
        if (packMatch) {
            return packMatch[1];
        }
        const parts = currentPath.split("/");
        const file = parts[parts.length - 1];
        return file.replace(/\.[^.]+$/, "") || file;
    }

    Plasmoid.icon: "preferences-desktop-wallpaper"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: currentPath ? ("Wallpaper · " + currentName) : "Wallpaper"
    toolTipSubText: "Middle-click for random"

    // qmllint disable missing-property
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Next wallpaper"
            icon.name: "go-next"
            onTriggered: root.triggerAction("next")
        },
        PlasmaCore.Action {
            text: "Previous wallpaper"
            icon.name: "go-previous"
            onTriggered: root.triggerAction("prev")
        },
        PlasmaCore.Action {
            text: "Random wallpaper"
            icon.name: "media-playlist-shuffle"
            onTriggered: root.triggerAction("random")
        },
        PlasmaCore.Action {
            text: "Refresh wallpapers"
            icon.name: "view-refresh"
            onTriggered: root.refreshList()
        }
    ]
    // qmllint enable missing-property

    RunCommand {
        id: runner
    }

    Timer {
        id: debounceTimer

        interval: 200
        repeat: false
        onTriggered: root.flushPendingCommand()
    }

    function shellQuote(arg: string): string {
        return "'" + arg.replace(/'/g, "'\\''") + "'";
    }

    function pathToUrl(path: string): string {
        if (!path) {
            return "";
        }
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function applyCurrentJson(raw: string): void {
        const trimmed = raw.trim();
        if (!trimmed) {
            return;
        }
        const parsed = JSON.parse(trimmed);
        if (!pendingPath && !pendingAction) {
            currentPath = parsed.current || "";
        }
        lastError = "";
    }

    function refreshList(): void {
        runner.exec(cliBin + " list", function (res) {
            if (res.exitCode !== 0) {
                lastError = (res.stderr || "wallpaper-kde list failed").trim();
                return;
            }
            const trimmed = res.stdout.trim();
            if (!trimmed) {
                return;
            }
            const parsed = JSON.parse(trimmed);
            wallpapers = parsed.wallpapers;
            if (!pendingPath && !pendingAction && !applyInFlight) {
                currentPath = parsed.current || "";
            }
            lastError = "";
        });
    }

    function selectWallpaper(path: string): void {
        if (!path) {
            return;
        }
        pendingAction = "";
        currentPath = path;
        pendingPath = path;
        debounceTimer.restart();
    }

    function triggerAction(action: string): void {
        debounceTimer.stop();
        pendingPath = "";
        pendingAction = action;
        flushPendingCommand();
    }

    function flushPendingCommand(): void {
        if (applyInFlight) {
            return;
        }

        if (pendingAction.length > 0) {
            const action = pendingAction;
            pendingAction = "";
            applyInFlight = true;
            runner.exec(cliBin + " " + action, function (res) {
                applyInFlight = false;
                if (res.exitCode !== 0) {
                    lastError = (res.stderr || ("wallpaper-kde " + action + " failed")).trim();
                } else {
                    applyCurrentJson(res.stdout);
                }
                if (pendingAction.length > 0 || (!debounceTimer.running && pendingPath.length > 0)) {
                    flushPendingCommand();
                }
            });
            return;
        }

        if (!debounceTimer.running && pendingPath.length > 0) {
            const targetPath = pendingPath;
            pendingPath = "";
            applyInFlight = true;
            runner.exec(cliBin + " set " + shellQuote(targetPath), function (res) {
                applyInFlight = false;
                if (res.exitCode !== 0) {
                    lastError = (res.stderr || "wallpaper-kde set failed").trim();
                } else {
                    applyCurrentJson(res.stdout);
                }
                if (pendingAction.length > 0 || (!debounceTimer.running && pendingPath.length > 0)) {
                    flushPendingCommand();
                }
            });
        }
    }

    onExpandedChanged: {
        if (root.expanded) {
            refreshList();
        }
    }

    Component.onCompleted: {
        refreshList();
    }

    compactRepresentation: CompactRepresentation {
        appletRoot: root
    }

    fullRepresentation: FullRepresentation {
        appletRoot: root
    }
}
