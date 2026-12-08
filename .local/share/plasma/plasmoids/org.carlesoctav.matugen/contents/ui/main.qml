pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property string cliBin: "$HOME/.local/bin/matugen-kde"

    readonly property var schemes: [
        { label: "Tonal Spot", slug: "scheme-tonal-spot" },
        { label: "Fidelity", slug: "scheme-fidelity" },
        { label: "Vibrant", slug: "scheme-vibrant" },
        { label: "Expressive", slug: "scheme-expressive" },
        { label: "Content", slug: "scheme-content" },
        { label: "Rainbow", slug: "scheme-rainbow" },
        { label: "Fruit Salad", slug: "scheme-fruit-salad" },
        { label: "Neutral", slug: "scheme-neutral" }
    ]

    property string wallpaper: ""
    property string mode: "dark"
    property string scheme: "scheme-tonal-spot"
    property int sourceIndex: 0
    property real contrast: 0.0
    property bool paused: false
    property var sourceColors: []
    property var paletteColors: ({
        surface: "",
        surface_container: "",
        primary: "",
        secondary: "",
        tertiary: "",
        on_surface: ""
    })
    property string lastError: ""
    property var pendingOptions: ({})
    property var inFlightOptions: ({})
    property bool setInFlight: false

    readonly property bool busy: runner.busy

    readonly property int schemeIndex: {
        for (let i = 0; i < schemes.length; i++) {
            if (schemes[i].slug === scheme) {
                return i;
            }
        }
        return 0;
    }

    readonly property string schemeLabel: schemes[schemeIndex].label
    readonly property string modeLabel: mode === "light" ? "Light" : "Dark"

    readonly property string wallpaperName: {
        if (!wallpaper) {
            return "";
        }
        const packMatch = wallpaper.match(/\/wallpapers\/([^/]+)\/contents\//);
        if (packMatch) {
            return packMatch[1];
        }
        const parts = wallpaper.split("/");
        return parts[parts.length - 1];
    }

    Plasmoid.icon: "preferences-desktop-theme-global"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: paused ? "Matugen · Paused" : ("Matugen · " + modeLabel + " · " + schemeLabel)
    toolTipSubText: wallpaperName

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.paused ? "Resume automatic theming" : "Pause automatic theming"
            icon.name: root.paused ? "media-playback-start" : "media-playback-pause"
            onTriggered: root.setOption("--paused " + (root.paused ? "false" : "true"))
        },
        PlasmaCore.Action {
            text: "Re-apply theme"
            icon.name: "view-refresh"
            onTriggered: root.forceApply()
        }
    ]

    RunCommand {
        id: runner
    }

    Timer {
        id: debounceTimer

        interval: 250
        repeat: false
        onTriggered: root.flushPendingOptions()
    }

    function applyOptimisticOption(flag: string, val: string): void {
        if (flag === "--mode") {
            mode = val;
        } else if (flag === "--scheme") {
            scheme = val;
        } else if (flag === "--index") {
            sourceIndex = parseInt(val, 10);
        } else if (flag === "--contrast") {
            contrast = parseFloat(val);
        } else if (flag === "--paused") {
            paused = (val === "true");
        }
    }

    function applyStatusJson(raw: string): void {
        const trimmed = raw.trim();
        if (!trimmed) {
            return;
        }
        const parsed = JSON.parse(trimmed);
        wallpaper = parsed.wallpaper;
        mode = parsed.mode;
        scheme = parsed.scheme;
        sourceIndex = parsed.source_index;
        contrast = parsed.contrast;
        paused = parsed.paused;
        sourceColors = parsed.source_colors;
        paletteColors = parsed.colors;
        for (const flag in inFlightOptions) {
            applyOptimisticOption(flag, inFlightOptions[flag]);
        }
        for (const flag in pendingOptions) {
            applyOptimisticOption(flag, pendingOptions[flag]);
        }
        lastError = "";
    }

    function refreshStatus(): void {
        runner.exec(cliBin + " status", function (res) {
            if (res.exitCode !== 0) {
                lastError = (res.stderr || "matugen-kde status failed").trim();
                return;
            }
            applyStatusJson(res.stdout);
        });
    }

    function setOption(flagArgs: string): void {
        const parts = flagArgs.trim().split(/\s+/);
        const flag = parts[0];
        const val = parts[1];
        applyOptimisticOption(flag, val);
        pendingOptions[flag] = val;
        debounceTimer.restart();
    }

    function flushPendingOptions(): void {
        if (setInFlight) {
            return;
        }
        const flags = Object.keys(pendingOptions);
        if (flags.length === 0) {
            return;
        }
        const args = [];
        for (let i = 0; i < flags.length; i++) {
            const flag = flags[i];
            const val = pendingOptions[flag];
            args.push(flag === "--contrast" ? (flag + "=" + val) : (flag + " " + val));
        }
        inFlightOptions = pendingOptions;
        pendingOptions = ({});
        setInFlight = true;

        runner.exec(cliBin + " set " + args.join(" "), function (res) {
            setInFlight = false;
            inFlightOptions = ({});
            if (res.exitCode !== 0) {
                lastError = (res.stderr || "matugen-kde set failed").trim();
            } else {
                applyStatusJson(res.stdout);
            }
            if (!debounceTimer.running && Object.keys(pendingOptions).length > 0) {
                flushPendingOptions();
            }
        });
    }

    function forceApply(): void {
        runner.exec(cliBin + " apply --force", function (res) {
            if (res.exitCode !== 0) {
                lastError = (res.stderr || "matugen-kde apply failed").trim();
                return;
            }
            refreshStatus();
        });
    }

    onExpandedChanged: function (isExpanded) {
        if (isExpanded) {
            refreshStatus();
        }
    }

    Component.onCompleted: {
        refreshStatus();
    }

    compactRepresentation: CompactRepresentation {
        appletRoot: root
    }

    fullRepresentation: FullRepresentation {
        appletRoot: root
    }
}
