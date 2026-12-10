// Workspaces del monitor de esta barra. Un solo indicador de acento que se DESLIZA
// al workspace activo (en kilroy/parkrat, bar.skew, un paralelogramo como su CSS).
// Cada workspace muestra su número + los iconos de las apps que tiene (máx. 3, "+n"
// si hay más); los vacíos quedan atenuados. Urgente = accent2 latiendo.
// Clic = ir; rueda = workspace vecino (e±1). Respaldo del original: Workspaces.qml.bak-claude
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

Item {
    id: wsRoot
    required property HyprlandMonitor monitor
    height: parent ? parent.height : 28
    implicitWidth: row.implicitWidth
    width: implicitWidth

    readonly property var wsList: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === wsRoot.monitor)
    readonly property int activeIndex: wsList.indexOf(wsRoot.monitor?.activeWorkspace)
    // itemAt no es reactivo: rep.count fuerza a recalcular cuando nacen los delegados.
    readonly property Item activeItem: rep.count > 0 && activeIndex >= 0 ? rep.itemAt(activeIndex) : null

    // ── Indicador deslizante (detrás de los botones) ─────────────────────────
    Item {
        id: indicator
        visible: wsRoot.activeItem !== null
        x: wsRoot.activeItem ? wsRoot.activeItem.x : 0
        width: wsRoot.activeItem ? wsRoot.activeItem.width : 0
        height: wsRoot.height - 6
        anchors.verticalCenter: parent.verticalCenter
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Rectangle {
            visible: !Tokens.bar.skew
            anchors.fill: parent
            radius: Tokens.innerRadius
            color: Tokens.accent
        }
        Shape {
            visible: Tokens.bar.skew
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                id: para
                strokeWidth: 0
                fillColor: Tokens.accent
                readonly property real k: indicator.height * 0.25   // inclinación ~14°
                startX: k; startY: 0
                PathLine { x: indicator.width; y: 0 }
                PathLine { x: indicator.width - para.k; y: indicator.height }
                PathLine { x: 0; y: indicator.height }
                PathLine { x: para.k; y: 0 }
            }
        }
    }

    Row {
        id: row
        height: parent.height
        spacing: 2

        Repeater {
            id: rep
            model: wsRoot.wsList

            Item {
                id: ws
                required property HyprlandWorkspace modelData
                readonly property bool active: modelData === wsRoot.monitor?.activeWorkspace
                readonly property bool urgent: modelData.urgent
                // Ventanas de este workspace -> appId (Wayland) o class (IPC de Hyprland).
                readonly property var apps: {
                    const seen = [];
                    for (const t of Hyprland.toplevels.values) {
                        if (t.workspace !== ws.modelData) continue;
                        const id = t.wayland?.appId ?? t.lastIpcObject?.class ?? "";
                        if (id !== "" && !seen.includes(id)) seen.push(id);
                    }
                    return seen;
                }
                readonly property bool empty: apps.length === 0
                readonly property bool hovered: hov.hovered   // lo pide Tooltip
                readonly property color fg: active || urgent ? Tokens.surface : Tokens.textMuted

                width: Math.max(28, content.implicitWidth + 16)
                height: wsRoot.height - 6
                anchors.verticalCenter: parent.verticalCenter
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                // Hover y urgente (el activo lo pinta el indicador).
                Rectangle {
                    anchors.fill: parent
                    radius: Tokens.innerRadius
                    color: ws.urgent && !ws.active ? Tokens.accent2
                         : hov.hovered && !ws.active ? Tokens.tokenColor("textMuted", 0.14) : "transparent"
                    SequentialAnimation on opacity {
                        running: ws.urgent && !ws.active
                        loops: Animation.Infinite
                        alwaysRunToEnd: true   // al dejar de ser urgente termina en opacidad 1
                        NumberAnimation { to: 0.45; duration: 550; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                    }
                }

                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: 5
                    scale: hov.hovered && !ws.active ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: Tokens.dataFont
                        font.pixelSize: 13
                        font.weight: ws.active ? Font.ExtraBold : Font.DemiBold
                        font.features: { "tnum": 1 }
                        color: ws.fg
                        opacity: ws.empty && !ws.active ? 0.45 : 1
                        text: ws.modelData.name
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                    Repeater {
                        model: ws.apps.slice(0, 3)
                        IconImage {
                            required property string modelData
                            readonly property var entry: DesktopEntries.heuristicLookup(modelData)
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 15
                            opacity: ws.active ? 1 : 0.7
                            source: Quickshell.iconPath(entry?.icon ?? modelData, "application-x-executable")
                        }
                    }
                    Text {
                        visible: ws.apps.length > 3
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: ws.fg
                        text: "+" + (ws.apps.length - 3)
                    }
                }

                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: ws.modelData.activate() }
                Tooltip {
                    target: ws
                    text: ws.empty ? "Workspace " + ws.modelData.name + " · vacío"
                                   : "Workspace " + ws.modelData.name + " · " + ws.apps.join(", ")
                }
            }
        }
    }

    WheelHandler {
        onWheel: ev => Hyprland.dispatch(`hl.dsp.focus({workspace="${ev.angleDelta.y > 0 ? "e-1" : "e+1"}"})`)
    }
}
