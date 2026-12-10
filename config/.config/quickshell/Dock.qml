// Dock central (el group/dock de waybar): pins + separador + apps abiertas, en el
// orden de group/dock.modules de waybar/config.jsonc (WaybarCfg), así un pin
// nuevo se agrega en un solo lugar. Medidas de los pins por tema: Tokens.bar.pin.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Row {
    id: dock
    required property ShellScreen screen
    height: parent ? parent.height : 40
    readonly property var pin: Tokens.bar.pin
    readonly property var modules: WaybarCfg.cfg["group/dock"]?.modules ?? []

    // ── Magnificación estilo macOS ───────────────────────────────────────────
    // Cada icono crece según su distancia al cursor (campana gaussiana, ±σ px) y
    // crece hacia ARRIBA (origen abajo): no cambia el ancho del dock, así la
    // ventana no se redimensiona por cuadro. Island del dock va sin clip.
    property bool revealed: true          // DockBar: el dock está a la vista
    readonly property real magMax: 0.55   // +55 % en el icono bajo el cursor
    readonly property real magSigma: 52
    readonly property real mx: dockHover.point.position.x
    function mag(item) {
        if (!dockHover.hovered || !item) return 1;
        const c = item.mapToItem(dock, item.width / 2, 0).x;
        const d = c - dock.mx;
        return 1 + dock.magMax * Math.exp(-(d * d) / (2 * dock.magSigma * dock.magSigma));
    }
    HoverHandler { id: dockHover }

    Repeater {
        model: dock.modules

        Loader {
            id: slot
            required property string modelData
            required property int index
            readonly property bool magnifies: modelData !== "custom/dock-sep" && modelData !== "wlr/taskbar"
            property real s: magnifies ? dock.mag(slot) : 1
            Behavior on s { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
            // Entrada escalonada: al aparecer el dock los iconos suben en ola.
            property real enter: dock.revealed ? 1 : 0
            Behavior on enter {
                SequentialAnimation {
                    PauseAnimation { duration: dock.revealed ? slot.index * 22 : 0 }
                    NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                }
            }
            opacity: 0.2 + 0.8 * enter
            z: s > 1.01 ? 1 : 0
            transform: [
                Scale { origin.x: slot.width / 2; origin.y: slot.height; xScale: slot.s; yScale: slot.s },
                Translate { y: (1 - slot.enter) * 14 }
            ]
            readonly property var def: WaybarCfg.cfg[modelData] ?? ({})
            height: dock.height
            sourceComponent: modelData === "custom/dock-sep" ? sepComp
                           : modelData === "wlr/taskbar" ? taskbarComp
                           : def.exec ? statusPinComp : pinComp
        }
    }

    // ── Pin fijo: glifo, clic = lanzar, derecho = menú (Nueva ventana / Cerrar...) ──
    Component {
        id: pinComp
        BarButton {
            id: pb
            readonly property var def: parent.def
            height: parent.height - 2 * dock.pin.marginY
            y: dock.pin.marginY
            padX: dock.pin.padX
            icon: def.format ?? ""
            iconSize: dock.pin.size
            tooltip: def["tooltip-format"] ?? ""
            onClicked: Quickshell.execDetached(["sh", "-c", WaybarCfg.expand(def["on-click"])])
            onRightClicked: if (def.menu) pinMenu.open()
            Menu { id: pinMenu; anchorItem: pb; entries: WaybarCfg.menuFor(pb.def) }
        }
    }

    // ── Pin con estado (ollama, llama): corre el `exec` de waybar cada `interval` s
    // y usa su JSON {text, class, tooltip}. Opacidad por clase, como los CSS:
    // off 0.35, idle/loading 0.6. Los scripts refrescan a waybar con pkill -RTMIN,
    // que acá no llega: se re-consulta tras cada clic. ──
    Component {
        id: statusPinComp
        BarButton {
            id: sp
            readonly property var def: parent.def
            property var state: ({ text: "", class: "off", tooltip: "" })
            height: parent.height - 2 * dock.pin.marginY
            y: dock.pin.marginY
            padX: dock.pin.padX
            icon: state.text
            iconSize: dock.pin.size
            tooltip: state.tooltip ?? ""
            opacity: state.class === "off" ? 0.35 : (state.class === "idle" || state.class === "loading") ? 0.6 : 1

            function refresh() { if (!poll.running) poll.running = true }
            Process {
                id: poll
                command: ["sh", "-c", WaybarCfg.expand(sp.def.exec)]
                stdout: StdioCollector {
                    onStreamFinished: { try { sp.state = JSON.parse(text.trim().split("\n").pop()); } catch (e) {} }
                }
            }
            Timer { interval: (sp.def.interval ?? 15) * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: sp.refresh() }
            Timer { id: after1; interval: 800; onTriggered: { sp.refresh(); after2.restart() } }
            Timer { id: after2; interval: 3000; onTriggered: sp.refresh() }

            onClicked: { Quickshell.execDetached(["sh", "-c", WaybarCfg.expand(def["on-click"])]); after1.restart() }
            onRightClicked: if (def.menu) statusMenu.open()
            Menu {
                id: statusMenu
                anchorItem: sp
                entries: WaybarCfg.menuFor(sp.def).map(e => e.separator ? e : ({ label: e.label, run: () => { e.run(); after1.restart() } }))
            }
        }
    }

    // ── Separador pins | abiertas: línea del color de borde del tema ──
    Component {
        id: sepComp
        Item {
            width: 14
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, Tokens.shape.border)
                height: parent.height - 14
                color: Tokens.tokenColor(Tokens.shape.borderColor)
            }
        }
    }

    // ── Apps abiertas en ESTE monitor (wlr/taskbar): icono de la .desktop, activa =
    // bloque de acento como el workspace activo. Clic activar, medio cerrar,
    // derecho minimizar (lo mismo que tenía waybar). ──
    Component {
        id: taskbarComp
        Row {
            spacing: 4
            Repeater {
                model: ToplevelManager.toplevels.values.filter(t => t.screens.includes(dock.screen))
                Rectangle {
                    id: task
                    required property Toplevel modelData
                    property real s: dock.mag(task)
                    Behavior on s { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                    z: s > 1.01 ? 1 : 0
                    transform: Scale { origin.x: task.width / 2; origin.y: task.height; xScale: task.s; yScale: task.s }
                    readonly property var entry: DesktopEntries.heuristicLookup(modelData.appId)
                    width: 24 + 10
                    height: dock.height - 8
                    y: 4
                    radius: Tokens.innerRadius
                    color: modelData.activated ? Tokens.accent
                         : th.hovered ? Tokens.tokenColor("textMuted", 0.14) : "transparent"
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 24
                        source: Quickshell.iconPath(task.entry?.icon ?? task.modelData.appId, "application-x-executable")
                    }
                    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: task.modelData.activate() }
                    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: task.modelData.close() }
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: task.modelData.minimized = true }
                    Tooltip { target: task; text: task.modelData.title ?? "" }
                    readonly property bool hovered: th.hovered
                }
            }
        }
    }
}
