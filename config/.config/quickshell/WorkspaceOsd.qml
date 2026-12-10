// OSD de cambio de escritorio: al cambiar de workspace aparece al centro del monitor
// enfocado una tarjeta de vidrio con el número grande (entra DESDE el lado hacia el
// que te moviste) y un mini mapa de los workspaces de ese monitor con los iconos
// reales de sus apps; el resaltado salta con resorte al destino. Se va a los 1.1 s.
// Sin input (mask vacía), no reserva espacio. Se calla en pantalla completa y en los
// primeros 1.5 s de sesión. La ventana queda mapeada (transparente) y anima en QML.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property ShellScreen modelData
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        readonly property var wsList: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === win.monitor)
        readonly property HyprlandWorkspace current: monitor?.activeWorkspace ?? null
        readonly property int activeIndex: wsList.indexOf(current)

        property bool shown: false
        property int dir: 1              // +1 avanzaste, -1 retrocediste
        property int lastId: -1
        property bool armed: false

        screen: modelData
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-wsosd"
        mask: Region {}
        color: "transparent"
        implicitWidth: card.width + card.shadowMargin * 2 + 40
        implicitHeight: card.height + card.shadowMargin * 2 + 40

        Timer { interval: 1500; running: true; onTriggered: { win.armed = true; win.lastId = win.current?.id ?? -1 } }
        Timer { id: hideT; interval: 1100; onTriggered: win.shown = false }

        function pop() {
            const ws = win.current;
            if (!ws || ws.id <= 0) return;
            if (ws.id === win.lastId) return;
            win.dir = win.lastId < 0 || ws.id > win.lastId ? 1 : -1;
            win.lastId = ws.id;
            if (!win.armed || Hyprland.focusedMonitor !== win.monitor || ws.hasFullscreen) return;
            win.shown = true;
            numAnim.restart();
            hideT.restart();
        }
        onCurrentChanged: pop()

        Item {
            id: stage
            anchors.fill: parent
            opacity: win.shown ? 1 : 0
            scale: win.shown ? 1 : 0.92
            Behavior on opacity { NumberAnimation { duration: win.shown ? 160 : 320; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: win.shown ? 380 : 320
                                                  easing.type: win.shown ? Easing.OutBack : Easing.InCubic
                                                  easing.overshoot: 1.5 } }

            Card {
                id: card
                frameRole: "osd"
                anchors.centerIn: parent
                padding: 18
                stripeColor: "transparent"
                width: col.implicitWidth + 2 * padding
                height: col.implicitHeight + 2 * padding

                Column {
                    id: col
                    spacing: 14

                    // ── Número grande con entrada direccional ─────────────────
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(140, numRow.implicitWidth)
                        height: numRow.implicitHeight
                        clip: true
                        Row {
                            id: numRow
                            spacing: 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            Text {
                                id: num
                                anchors.verticalCenter: parent.verticalCenter
                                font.family: Tokens.displayFont
                                font.pixelSize: 52
                                font.weight: Font.Black
                                font.features: { "tnum": 1 }
                                color: Tokens.accent
                                text: win.current?.name ?? ""
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    font.letterSpacing: 2
                                    color: Tokens.textMuted
                                    text: "ESCRITORIO"
                                }
                                Text {
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    color: Tokens.text
                                    readonly property int n: Hyprland.toplevels.values.filter(t => t.workspace === win.current).length
                                    text: n === 0 ? "vacío" : n === 1 ? "1 ventana" : n + " ventanas"
                                }
                            }
                        }
                        ParallelAnimation {
                            id: numAnim
                            NumberAnimation { target: numRow; property: "anchors.horizontalCenterOffset"
                                              from: win.dir * 60; to: 0; duration: 420; easing.type: Easing.OutExpo }
                            NumberAnimation { target: numRow; property: "opacity"; from: 0; to: 1; duration: 260 }
                        }
                    }

                    // ── Mini mapa ─────────────────────────────────────────────
                    Item {
                        id: map
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: tiles.implicitWidth
                        height: 46
                        readonly property Item activeTile: rep.count > 0 && win.activeIndex >= 0 ? rep.itemAt(win.activeIndex) : null

                        // Resaltado con resorte (detrás de los tiles).
                        Rectangle {
                            visible: map.activeTile !== null
                            x: map.activeTile ? map.activeTile.x - 2 : 0
                            y: -2
                            width: (map.activeTile?.width ?? 0) + 4
                            height: map.height + 4
                            radius: Tokens.innerRadius + 2
                            color: Tokens.accent
                            Behavior on x { enabled: win.shown; NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.8 } }
                        }

                        Row {
                            id: tiles
                            spacing: 8
                            Repeater {
                                id: rep
                                model: win.wsList
                                Rectangle {
                                    id: tile
                                    required property HyprlandWorkspace modelData
                                    readonly property bool active: modelData === win.current
                                    readonly property var apps: {
                                        const seen = [];
                                        for (const t of Hyprland.toplevels.values) {
                                            if (t.workspace !== tile.modelData) continue;
                                            const id = t.wayland?.appId ?? t.lastIpcObject?.class ?? "";
                                            if (id !== "" && !seen.includes(id)) seen.push(id);
                                        }
                                        return seen;
                                    }
                                    width: 70; height: map.height
                                    radius: Tokens.innerRadius
                                    color: active ? Tokens.surface : Tokens.tokenColor("textMuted", 0.12)
                                    Behavior on color { ColorAnimation { duration: 200 } }

                                    Text {
                                        x: 6; y: 3
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: tile.active ? Tokens.accent : Tokens.textMuted
                                        text: tile.modelData.name
                                    }
                                    Row {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: 4
                                        spacing: 3
                                        Repeater {
                                            model: tile.apps.slice(0, 3)
                                            IconImage {
                                                required property string modelData
                                                readonly property var entry: DesktopEntries.heuristicLookup(modelData)
                                                implicitSize: 16
                                                opacity: tile.active ? 1 : 0.65
                                                source: Quickshell.iconPath(entry?.icon ?? modelData, "application-x-executable")
                                            }
                                        }
                                    }
                                    // Vacío: un puntito tenue al centro.
                                    Rectangle {
                                        visible: tile.apps.length === 0
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: 4
                                        width: 5; height: 5; radius: 2.5
                                        color: Tokens.tokenColor("textMuted", 0.5)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
