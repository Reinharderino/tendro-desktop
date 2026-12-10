// Barra superior (reemplazo de waybar, en construcción por fases). Una por monitor.
// Arriba sólo dos islas: izquierda (launcher, workspaces) y derecha (estado,
// privacidad, bandeja, apagado). El centro es del notch (Notch.qml, hub con reloj,
// OSD, notificaciones, reproductor y dashboard) y el dock baja (DockBar.qml).
// Forma y colores por tema: Tokens.bar (shapes.json) + Island/Card.
// Sólo se carga con `bar: "quickshell"` en shell.json (ShellCfg); si no, waybar.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets

Variants {
    model: ShellCfg.bar === "quickshell" ? Quickshell.screens : []

    Scope {
    id: perScreen
    required property ShellScreen modelData

    // El centro de arriba es del notch (hub) y el dock vive abajo con autohide.
    Notch { modelData: perScreen.modelData }
    DockBar { modelData: perScreen.modelData }

    PanelWindow {
        id: bar
        readonly property ShellScreen modelData: perScreen.modelData
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        readonly property bool islands: Tokens.barIslands
        readonly property int islandTop: islands ? Tokens.bar.top : 0
        readonly property int islandHeight: islands ? Tokens.barTotal - Tokens.bar.top - Tokens.bar.bottom
                                                    : Tokens.barTotal - (Tokens.bar.edgeSize ?? 0)

        screen: modelData
        anchors { top: true; left: true; right: true }
        implicitHeight: Tokens.barTotal
        exclusiveZone: Tokens.barTotal
        WlrLayershell.namespace: "qs-bar"
        WlrLayershell.layer: WlrLayer.Top
        color: "transparent"

        // ── Franja de borde a borde (temas solid) ─────────────────────────────
        Rectangle {
            visible: !bar.islands
            anchors.fill: parent
            color: Tokens.tokenColor(Tokens.bar.fill ?? "surface")
            // valle-nevado: línea de acento abajo.
            Rectangle {
                visible: Tokens.bar.edge === "line"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Tokens.bar.edgeSize ?? 2
                color: Tokens.accent
            }
            // kilroy: cinta de peligro a 45° (accent / border) abajo, como su CSS.
            Item {
                visible: Tokens.bar.edge === "hazard"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Tokens.bar.edgeSize ?? 3
                clip: true
                Row {
                    x: -14
                    Repeater {
                        model: Math.ceil(bar.width / 14) + 2
                        Item {
                            width: 14; height: 3
                            Rectangle { width: 7; height: 3; color: Tokens.accent }
                            Rectangle { x: 7; width: 7; height: 3; color: Tokens.border }
                        }
                    }
                }
            }
        }

        // ── Izquierda ─────────────────────────────────────────────────────────
        Row {
            id: leftRow
            x: bar.islands ? 8 : 0
            y: bar.islandTop
            height: bar.islandHeight
            spacing: bar.islands ? 12 : 0

            Island {
                height: parent.height
                frameRole: "bar"
                BarButton {
                    icon: "\u{F003B}" // nf-md-apps, el mismo glifo de custom/launcher
                    iconSize: 18
                    fg: Tokens.accent
                    onClicked: Hub.launcher = !Hub.launcher   // el launcher vive en el notch
                }
                Workspaces { monitor: bar.monitor }
                Visualizer {}   // espectro de cava; sólo mientras algo suena
            }

        }

        // ── Derecha ───────────────────────────────────────────────────────────
        Island {
            frameRole: "bar"
            anchors.right: parent.right
            anchors.rightMargin: bar.islands ? 8 : 0
            y: bar.islandTop
            height: bar.islandHeight

            StatusModules {}


            // Privacidad: sólo aparece si algo graba el mic o la pantalla (el `privacy`
            // de waybar). Se mira la clase de los streams de PipeWire.
            Row {
                readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream)
                readonly property bool mic: streams.some(n => n.properties["media.class"] === "Stream/Input/Audio")
                readonly property bool screen: streams.some(n => n.properties["media.class"] === "Stream/Input/Video")
                height: parent.height
                Repeater {
                    model: [{ on: parent.screen, icon: "\u{F0379}", tip: "Pantalla compartida" },
                            { on: parent.mic, icon: "\u{F036C}", tip: "Micrófono en uso" }]
                    BarButton {
                        required property var modelData
                        visible: modelData.on
                        icon: modelData.icon
                        fg: Tokens.accent2
                        tooltip: modelData.tip
                    }
                }
            }

            // Bandeja (tray): clic = activar, derecho = menú nativo de la app.
            Repeater {
                model: SystemTray.items.values
                Item {
                    id: trayItem
                    required property SystemTrayItem modelData
                    width: 26; height: parent.height
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 16
                        source: trayItem.modelData.icon
                        // Pasivo = atenuado, como el -gtk-icon-effect: dim de waybar.
                        opacity: trayItem.modelData.status === Status.Passive ? 0.45 : 1
                    }
                    // Menú de la app (dbusmenu) dibujado con Menu.qml, como el de temas:
                    // el QMenu nativo salía con el estilo Fusion. `sub` = submenú abierto.
                    property var sub: null
                    QsMenuOpener { id: rootOp; menu: trayItem.modelData.hasMenu ? trayItem.modelData.menu : null }
                    QsMenuOpener { id: subOp; menu: trayItem.sub }
                    function openMenu() { sub = null; trayMenu.open() }
                    Menu {
                        id: trayMenu
                        anchorItem: trayItem
                        entries: (trayItem.sub
                                    ? [{ label: "Atrás", icon: "\u{F004D}", keep: true, run: () => trayItem.sub = null }, { separator: true }]
                                    : [])
                            .concat(((trayItem.sub ? subOp : rootOp).children?.values ?? []).map(e => ({
                                separator: e.isSeparator,
                                label: (e.text ?? "").replace(/_(?!_)/g, ""),   // sin mnemónicos GTK (_Salir)
                                image: e.icon,
                                enabled: e.enabled,
                                checked: e.checkState === Qt.Checked,
                                keep: e.hasChildren,
                                run: e.hasChildren ? (() => trayItem.sub = e) : (() => e.triggered())
                            })))
                    }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: trayItem.modelData.onlyMenu ? trayItem.openMenu() : trayItem.modelData.activate()
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: if (trayItem.modelData.hasMenu) trayItem.openMenu()
                    }
                }
            }

            // Ayuda: lista de atajos (KeysPanel.qml).
            BarButton {
                icon: "\u{F030C}" // nf-md-keyboard
                tooltip: "Atajos de teclado (SUPER+F1)"
                onClicked: Quickshell.execDetached(["qs", "ipc", "call", "keys", "toggle"])
            }

            BarButton {
                id: powerBtn
                icon: "\u{F0425}" // nf-md-power
                // Rojo de baliza y hover lleno, como #custom-power en waybar.
                fg: hovered ? Tokens.surface : Tokens.accent2
                hoverColor: Tokens.accent2
                tooltip: "Sesión (SUPER+ESC)"
                onClicked: Session.menu = true   // SessionMenu.qml: overlay con confirmación
            }
        }
    }
    }
}
