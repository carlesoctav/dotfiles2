pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Representation {
    id: full

    required property var appletRoot

    readonly property int labelColumnWidth: Kirigami.Units.gridUnit * 4

    collapseMarginsHint: true

    Layout.minimumWidth: Kirigami.Units.gridUnit * 17
    Layout.preferredWidth: Kirigami.Units.gridUnit * 18
    Layout.maximumWidth: Kirigami.Units.gridUnit * 22
    Layout.minimumHeight: contentColumn.implicitHeight + Kirigami.Units.largeSpacing * 2
    Layout.preferredHeight: contentColumn.implicitHeight + Kirigami.Units.largeSpacing * 2

    readonly property var paletteSlots: [
        { key: "surface", label: "Surface" },
        { key: "surface_container", label: "Container" },
        { key: "primary", label: "Primary" },
        { key: "secondary", label: "Secondary" },
        { key: "tertiary", label: "Tertiary" }
    ]

    ColumnLayout {
        id: contentColumn

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.mediumSpacing

        // 1. Top toolbar row
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaExtras.Heading {
                    Layout.fillWidth: true
                    level: 3
                    text: "Matugen"
                    elide: Text.ElideRight
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: {
                        const base = full.appletRoot.wallpaperName || "Material You";
                        return full.appletRoot.paused ? (base + " · Paused") : base;
                    }
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    elide: Text.ElideRight
                }
            }

            PlasmaComponents3.ToolButton {
                icon.name: full.appletRoot.paused ? "media-playback-start" : "media-playback-pause"
                checked: full.appletRoot.paused
                display: PlasmaComponents3.AbstractButton.IconOnly
                PlasmaComponents3.ToolTip.text: full.appletRoot.paused ? "Resume automatic theming" : "Pause automatic theming"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: full.appletRoot.setOption("--paused " + (full.appletRoot.paused ? "false" : "true"))
            }

            PlasmaComponents3.ToolButton {
                id: refreshButton

                icon.name: full.appletRoot.busy ? "" : "view-refresh"
                enabled: !full.appletRoot.busy
                display: PlasmaComponents3.AbstractButton.IconOnly
                PlasmaComponents3.ToolTip.text: "Re-apply theme"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: full.appletRoot.forceApply()

                PlasmaComponents3.BusyIndicator {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    running: full.appletRoot.busy
                    visible: full.appletRoot.busy
                }
            }
        }

        Kirigami.Separator {
            Layout.fillWidth: true
        }

        // 2. Mode row
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: "Dark"
                icon.name: "weather-clear-night"
                checkable: true
                checked: full.appletRoot.mode === "dark"
                onClicked: {
                    checked = Qt.binding(function () {
                        return full.appletRoot.mode === "dark";
                    });
                    if (full.appletRoot.mode !== "dark") {
                        full.appletRoot.setOption("--mode dark");
                    }
                }
            }

            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: "Light"
                icon.name: "weather-clear"
                checkable: true
                checked: full.appletRoot.mode === "light"
                onClicked: {
                    checked = Qt.binding(function () {
                        return full.appletRoot.mode === "light";
                    });
                    if (full.appletRoot.mode !== "light") {
                        full.appletRoot.setOption("--mode light");
                    }
                }
            }
        }

        // 3. Source color swatches row
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.mediumSpacing

            PlasmaComponents3.Label {
                Layout.preferredWidth: full.labelColumnWidth
                text: "Source"
                opacity: 0.85
            }

            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: full.appletRoot.sourceColors

                    delegate: Item {
                        id: swatchDelegate

                        required property int index
                        required property string modelData

                        readonly property bool isSelected: index === full.appletRoot.sourceIndex

                        width: 26
                        height: 26

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: swatchDelegate.isSelected ? 2 : 0
                            border.color: Kirigami.Theme.textColor

                            Rectangle {
                                anchors.centerIn: parent
                                width: swatchDelegate.isSelected ? 18 : 22
                                height: width
                                radius: width / 2
                                color: swatchDelegate.modelData
                                border.width: 1
                                border.color: Qt.rgba(0, 0, 0, 0.25)
                            }
                        }

                        MouseArea {
                            id: swatchMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: full.appletRoot.setOption("--index " + swatchDelegate.index)
                        }

                        PlasmaComponents3.ToolTip.text: swatchDelegate.modelData.toUpperCase()
                        PlasmaComponents3.ToolTip.visible: swatchMouse.containsMouse
                    }
                }

                PlasmaComponents3.Label {
                    visible: full.appletRoot.sourceColors.length === 0
                    text: "—"
                    opacity: 0.5
                }
            }
        }

        // 4. Scheme grid (non-scrollable)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: "Scheme"
                opacity: 0.85
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                uniformCellWidths: true
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: full.appletRoot.schemes

                    delegate: PlasmaComponents3.Button {
                        id: schemeButton

                        required property var modelData

                        Layout.fillWidth: true
                        text: modelData.label
                        checkable: true
                        checked: modelData.slug === full.appletRoot.scheme
                        onClicked: {
                            checked = Qt.binding(function () {
                                return schemeButton.modelData.slug === full.appletRoot.scheme;
                            });
                            if (schemeButton.modelData.slug !== full.appletRoot.scheme) {
                                full.appletRoot.setOption("--scheme " + schemeButton.modelData.slug);
                            }
                        }
                    }
                }
            }
        }

        // 5. Contrast row
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.mediumSpacing

            PlasmaComponents3.Label {
                Layout.preferredWidth: full.labelColumnWidth
                text: "Contrast"
                opacity: 0.85
            }

            PlasmaComponents3.Slider {
                id: contrastSlider

                Layout.fillWidth: true
                from: -0.5
                to: 1.0
                stepSize: 0.25
                snapMode: PlasmaComponents3.Slider.SnapAlways
                wheelEnabled: false

                function commitContrast(): void {
                    const val = Math.round(value * 100) / 100;
                    if (Math.abs(val - full.appletRoot.contrast) > 0.001) {
                        full.appletRoot.setOption("--contrast " + val.toFixed(2));
                    }
                }

                onPressedChanged: {
                    if (!pressed) {
                        commitContrast();
                    }
                }

                onMoved: {
                    if (!pressed) {
                        commitContrast();
                    }
                }
            }

            Binding {
                target: contrastSlider
                property: "value"
                value: full.appletRoot.contrast
                when: !contrastSlider.pressed
            }

            PlasmaComponents3.Label {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.2
                horizontalAlignment: Text.AlignRight
                text: contrastSlider.value.toFixed(2)
                font.family: Kirigami.Theme.fixedWidthFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.85
            }
        }

        // 6. Live palette strip
        Item {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            implicitHeight: 22

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Repeater {
                    model: full.paletteSlots

                    delegate: Rectangle {
                        id: paletteSegment

                        required property int index
                        required property var modelData

                        readonly property string hexColor: full.appletRoot.paletteColors[modelData.key] || ""

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: hexColor ? hexColor : Kirigami.Theme.backgroundColor
                        topLeftRadius: index === 0 ? 6 : 0
                        bottomLeftRadius: index === 0 ? 6 : 0
                        topRightRadius: index === full.paletteSlots.length - 1 ? 6 : 0
                        bottomRightRadius: index === full.paletteSlots.length - 1 ? 6 : 0

                        Behavior on color {
                            ColorAnimation {
                                duration: Kirigami.Units.shortDuration
                            }
                        }

                        MouseArea {
                            id: segmentMouse

                            anchors.fill: parent
                            hoverEnabled: true
                        }

                        PlasmaComponents3.ToolTip.text: paletteSegment.hexColor
                            ? (paletteSegment.modelData.label + " · " + paletteSegment.hexColor.toUpperCase())
                            : paletteSegment.modelData.label
                        PlasmaComponents3.ToolTip.visible: segmentMouse.containsMouse
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.18)
            }
        }

        PlasmaComponents3.Label {
            visible: full.appletRoot.lastError.length > 0
            Layout.fillWidth: true
            text: full.appletRoot.lastError
            color: Kirigami.Theme.negativeTextColor
            font: Kirigami.Theme.smallFont
            wrapMode: Text.Wrap
        }
    }
}
