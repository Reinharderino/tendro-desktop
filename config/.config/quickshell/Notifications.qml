// Popups de notificación: arriba a la derecha del monitor enfocado, debajo de
// la barra (ExclusionMode.Normal respeta su zona reservada). Las más nuevas arriba; una por app (Notifs agrupa).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: win
    visible: Notifs.popups.length > 0
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
    anchors { top: true; right: true }
    margins { top: 8; right: 8 }
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-notifications"
    color: "transparent"

    // Sombra fuera de la tarjeta: la ventana le reserva el margen.
    readonly property int pad: 22
    implicitWidth: 380 + pad * 2
    implicitHeight: Math.max(1, list.contentHeight + pad * 2)

    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: win.pad
        spacing: 14
        interactive: false
        model: Notifs.popups

        delegate: NotificationCard {
            required property var modelData
            n: modelData
            popup: true
            count: Notifs.counts[modelData.appName] ?? 1
            width: ListView.view.width
            height: implicitHeight
            onDone: Notifs.popupDone(n)
        }

        add: Transition {
            NumberAnimation { property: "x"; from: 60; to: 0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: 140; easing.type: Easing.OutCubic }
        }
    }
}
