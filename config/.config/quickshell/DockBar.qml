// Dock inferior con autohide (el centro de arriba es del notch). Mismo Dock.qml
// que antes vivía en la barra: pins de waybar/config.jsonc + apps abiertas.
//   · Aparece al llevar el mouse al borde de abajo (franja de 4 px bajo el dock)
//     o cuando el workspace está vacío (no hay nada que tapar).
//   · Se esconde 600 ms después de que el mouse sale.
//   · Sin espacio reservado: las ventanas usan todo el alto.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: dockWin
    required property ShellScreen modelData
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
    readonly property bool emptyWorkspace: (monitor?.activeWorkspace?.toplevels?.values?.length ?? 1) === 0

    property bool hovered: false
    readonly property bool shown: hovered || emptyWorkspace

    screen: modelData
    anchors.bottom: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "qs-dock"
    color: "transparent"

    readonly property int margin: 10
    readonly property int islandH: Tokens.islandHeight + (Tokens.barIslands ? 0 : 2 * Tokens.shape.border)
    implicitWidth: Math.min(modelData.width - 40, island.implicitWidth + 2 * 24)
    implicitHeight: islandH + margin + 40   // 40: aire para la magnificación (Dock.magMax)
    // Escondido, sólo la franja de abajo recibe el mouse; visible, la isla y el
    // hueco hasta el borde. Sin ese hueco el cursor, que entra por el borde, queda
    // fuera de la isla al aparecer: el dock se escondía a los 600 ms y el clic se perdía.
    mask: Region { item: dockWin.shown ? hotZone : trigger }

    Item {
        id: hotZone
        x: island.x; width: island.width
        y: Math.min(island.y, dockWin.height - dockWin.margin - island.height)
        height: dockWin.height - y
    }

    Item {
        id: trigger
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 4
    }

    HoverHandler {
        onHoveredChanged: hovered ? (hideTimer.stop(), dockWin.hovered = true) : hideTimer.restart()
    }
    Timer { id: hideTimer; interval: 600; onTriggered: dockWin.hovered = false }

    Island {
        id: island
        forceFloating: true
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, dockWin.implicitWidth - 48)
        height: dockWin.islandH
        // Escondido: además se baja lo que sobresale el marco externo, para que no asome.
        y: dockWin.shown ? dockWin.height - dockWin.margin - height : dockWin.height + 4 + island.frameOut
        clipContent: false
        frameRole: "dock"
        // Sube con resorte (se pasa un poco y asienta); baja directo.
        Behavior on y { NumberAnimation { duration: dockWin.shown ? 420 : 200
                                          easing.type: dockWin.shown ? Easing.OutBack : Easing.InCubic
                                          easing.overshoot: 1.4 } }
        Dock { screen: dockWin.modelData; revealed: dockWin.shown }
    }
}
