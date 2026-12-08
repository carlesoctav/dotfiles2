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

    Layout.minimumWidth: isVertical ? -1 : Kirigami.Units.iconSizes.smallMedium
    Layout.minimumHeight: isVertical ? Kirigami.Units.iconSizes.smallMedium : -1
    Layout.preferredWidth: isVertical ? -1 : Math.max(Kirigami.Units.iconSizes.medium, height)
    Layout.preferredHeight: isVertical ? Math.max(Kirigami.Units.iconSizes.medium, width) : -1

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton

    onPressed: function (mouse) {
        if (mouse.button === Qt.LeftButton) {
            wasExpanded = appletRoot.expanded;
        }
    }

    onClicked: function (mouse) {
        if (mouse.button === Qt.MiddleButton) {
            appletRoot.triggerAction("random");
        } else if (mouse.button === Qt.LeftButton) {
            appletRoot.expanded = !wasExpanded;
        }
    }

    Kirigami.Icon {
        id: panelIcon

        anchors.centerIn: parent
        width: compact.iconSize
        height: compact.iconSize
        source: "preferences-desktop-wallpaper"
        active: compact.containsMouse
    }
}
