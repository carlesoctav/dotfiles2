pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Representation {
    id: full

    required property var appletRoot

    readonly property var groupFilters: ["All", "Pictures", "System"]
    property string selectedGroup: "All"

    readonly property var filteredWallpapers: {
        const list = appletRoot.wallpapers;
        const query = searchField.text.trim().toLowerCase();
        const result = [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (selectedGroup !== "All" && item.group !== selectedGroup) {
                continue;
            }
            if (query.length > 0
                && item.name.toLowerCase().indexOf(query) === -1
                && item.group.toLowerCase().indexOf(query) === -1) {
                continue;
            }
            result.push(item);
        }
        return result;
    }

    collapseMarginsHint: true

    Layout.minimumWidth: 420
    Layout.preferredWidth: 456
    Layout.maximumWidth: 640
    Layout.minimumHeight: 380
    Layout.preferredHeight: 444

    ColumnLayout {
        id: contentColumn

        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.mediumSpacing

        // 1. Header row
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaExtras.Heading {
                    Layout.fillWidth: true
                    level: 3
                    text: "Wallpapers"
                    elide: Text.ElideRight
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: full.appletRoot.currentName
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    elide: Text.ElideRight
                }
            }

            PlasmaComponents3.ToolButton {
                icon.name: "go-previous"
                display: PlasmaComponents3.AbstractButton.IconOnly
                PlasmaComponents3.ToolTip.text: "Previous wallpaper"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: full.appletRoot.triggerAction("prev")
            }

            PlasmaComponents3.ToolButton {
                icon.name: "media-playlist-shuffle"
                display: PlasmaComponents3.AbstractButton.IconOnly
                PlasmaComponents3.ToolTip.text: "Random wallpaper"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: full.appletRoot.triggerAction("random")
            }

            PlasmaComponents3.ToolButton {
                icon.name: "go-next"
                display: PlasmaComponents3.AbstractButton.IconOnly
                PlasmaComponents3.ToolTip.text: "Next wallpaper"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: full.appletRoot.triggerAction("next")
            }

            PlasmaComponents3.ToolButton {
                icon.name: full.appletRoot.busy ? "" : "view-refresh"
                enabled: !full.appletRoot.busy
                display: PlasmaComponents3.AbstractButton.IconOnly
                PlasmaComponents3.ToolTip.text: "Refresh wallpapers"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: full.appletRoot.refreshList()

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

        // 2. Filter row
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: full.groupFilters

                delegate: PlasmaComponents3.Button {
                    id: filterButton

                    required property string modelData

                    text: modelData
                    checkable: true
                    checked: full.selectedGroup === modelData
                    onClicked: {
                        checked = Qt.binding(function () {
                            return full.selectedGroup === filterButton.modelData;
                        });
                        full.selectedGroup = filterButton.modelData;
                    }
                }
            }

            PlasmaExtras.SearchField {
                id: searchField

                Layout.fillWidth: true
                placeholderText: "Filter..."
            }
        }

        // 3. Thumbnail grid
        PlasmaComponents3.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff
            clip: true

            GridView {
                id: gridView

                readonly property int columns: 3
                readonly property int cardSpacing: Kirigami.Units.smallSpacing

                cellWidth: Math.max(80, Math.floor(width / columns))
                cellHeight: Math.round((cellWidth - cardSpacing) * 10 / 16) + cardSpacing
                model: full.filteredWallpapers
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                delegate: Item {
                    id: cardDelegate

                    required property var modelData

                    readonly property bool isActive: modelData.path === full.appletRoot.currentPath

                    width: gridView.cellWidth
                    height: gridView.cellHeight

                    Item {
                        id: cardFrame

                        anchors.fill: parent
                        anchors.margins: Math.floor(gridView.cardSpacing / 2)

                        Kirigami.ShadowedImage {
                            anchors.fill: parent
                            radius: 6
                            color: Kirigami.Theme.alternateBackgroundColor
                            source: full.appletRoot.pathToUrl(cardDelegate.modelData.path)
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 240
                            sourceSize.height: 150
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: nameLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
                            topLeftRadius: 0
                            topRightRadius: 0
                            bottomLeftRadius: 6
                            bottomRightRadius: 6
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.75) }
                            }

                            PlasmaComponents3.Label {
                                id: nameLabel

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: Kirigami.Units.smallSpacing
                                anchors.rightMargin: Kirigami.Units.smallSpacing
                                anchors.bottomMargin: Math.round(Kirigami.Units.smallSpacing * 0.6)
                                text: cardDelegate.modelData.name
                                color: "#ffffff"
                                font: Kirigami.Theme.smallFont
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            color: cardMouse.containsMouse && !cardDelegate.isActive
                                ? Qt.rgba(1, 1, 1, 0.08)
                                : "transparent"
                            border.width: cardDelegate.isActive ? 2.5 : (cardMouse.containsMouse ? 1.5 : 1)
                            border.color: cardDelegate.isActive
                                ? Kirigami.Theme.highlightColor
                                : (cardMouse.containsMouse
                                    ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.45)
                                    : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.16))
                        }

                        MouseArea {
                            id: cardMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: full.appletRoot.selectWallpaper(cardDelegate.modelData.path)
                        }

                        PlasmaComponents3.ToolTip.text: cardDelegate.modelData.name + " · " + cardDelegate.modelData.group
                        PlasmaComponents3.ToolTip.visible: cardMouse.containsMouse
                        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }

                PlasmaExtras.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.largeSpacing * 2
                    visible: gridView.count === 0
                    iconName: "preferences-desktop-wallpaper"
                    text: full.appletRoot.busy && full.appletRoot.wallpapers.length === 0
                        ? "Loading wallpapers..."
                        : "No matching wallpapers"
                }
            }
        }

        // 4. Error banner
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
