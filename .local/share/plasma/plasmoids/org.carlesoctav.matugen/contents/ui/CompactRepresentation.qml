pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

MouseArea {
    id: compact

    required property var appletRoot

    property bool wasExpanded: false

    readonly property bool isVertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int iconSize: Kirigami.Units.iconSizes.roundedIconSize(Math.min(width, height))
    readonly property color accentColor: appletRoot.paletteColors.primary ? appletRoot.paletteColors.primary : Kirigami.Theme.highlightColor

    Layout.minimumWidth: isVertical ? -1 : Kirigami.Units.iconSizes.smallMedium
    Layout.minimumHeight: isVertical ? Kirigami.Units.iconSizes.smallMedium : -1
    Layout.preferredWidth: isVertical ? -1 : Math.max(Kirigami.Units.iconSizes.medium, height)
    Layout.preferredHeight: isVertical ? Math.max(Kirigami.Units.iconSizes.medium, width) : -1

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton

    onPressed: {
        wasExpanded = appletRoot.expanded;
    }

    onClicked: {
        appletRoot.expanded = !wasExpanded;
    }

    Kirigami.Icon {
        id: panelIcon

        anchors.centerIn: parent
        width: compact.iconSize
        height: compact.iconSize
        source: "preferences-desktop-theme-global"
        active: compact.containsMouse
        opacity: compact.appletRoot.paused ? 0.45 : 1.0

        Behavior on opacity {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
            }
        }
    }

    Rectangle {
        id: accentDot

        readonly property int dotSize: Math.max(7, Math.round(compact.iconSize * 0.32))

        width: dotSize
        height: dotSize
        radius: dotSize / 2
        anchors.right: panelIcon.right
        anchors.bottom: panelIcon.bottom
        color: compact.accentColor
        opacity: compact.appletRoot.paused ? 0.45 : 1.0
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor

        Behavior on color {
            ColorAnimation {
                duration: Kirigami.Units.shortDuration
            }
        }
    }
}
