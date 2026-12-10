// Panel de ayuda: lista de atajos de teclado, leída EN VIVO de `hyprctl binds -j`
// (las descripciones son las `description = "..."` de hyprland.lua), así nunca queda
// desactualizada. Agrupada por tema, con pestañas SUPER / Todos y buscador.
//   · SUPER+F1, botón de teclado de la barra o `qs ipc call keys toggle`.
//   · Escribir filtra; Tab cambia de pestaña; Esc o clic afuera cierran.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool shown: false
    property bool superOnly: true
    property string query: ""
    property var binds: []          // [{ mods: [..], key, desc, group }]

    IpcHandler {
        target: "keys"
        function toggle(): void { root.shown = !root.shown }
        function open(): void { root.shown = true }
        function close(): void { root.shown = false }
    }

    onShownChanged: if (shown) { query = ""; proc.running = true }

    Process {
        id: proc
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: root.parse(text) }
    }

    // modmask de Hyprland -> nombres (orden de lectura habitual)
    readonly property var modBits: [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]
    function modsOf(mask) { return modBits.filter(b => (mask & b[0]) !== 0).map(b => b[1]) }

    function prettyKey(k) {
        const map = { left: "←", right: "→", up: "↑", down: "↓", Return: "Enter", space: "Espacio", Print: "ImpPant",
                      escape: "Esc", Escape: "Esc", Tab: "Tab", "mouse:272": "Clic izq", "mouse:273": "Clic der",
                      mouse_down: "Rueda ↓", mouse_up: "Rueda ↑", grave: "`", minus: "-", equal: "=", comma: ",", period: "." };
        if (map[k] !== undefined) return map[k];
        if (/^XF86/.test(k)) return k.replace(/^XF86/, "").replace(/Audio/, "").replace(/([a-z])([A-Z])/g, "$1 $2");
        return k.length === 1 ? k.toUpperCase() : k;
    }

    function groupOf(d) {
        const s = d.toLowerCase();
        if (/captur|grabar|ocr|satty/.test(s)) return "Captura";
        if (/volumen|audio|micr|silenci|medi|canci|reproduc|brillo/.test(s)) return "Audio y medios";
        if (/workspace|escritorio|special|especial/.test(s)) return "Workspaces";
        if (/ventana|foco|mover|minimiz|flotant|pantalla completa|grupo|tama|redimension|cerrar|pin/.test(s)) return "Ventanas";
        if (/abrir|lanzar|terminal|navegador|launcher|archivos|editor|app/.test(s)) return "Apps";
        return "Sistema";
    }
    readonly property var groupOrder: ["Ventanas", "Workspaces", "Apps", "Captura", "Audio y medios", "Sistema"]

    function parse(txt) {
        let arr = [];
        try { arr = JSON.parse(txt); } catch (e) { arr = []; }
        const seen = {};
        binds = arr.filter(b => (b.description ?? "") !== "")
            .map(b => ({ mods: modsOf(b.modmask ?? 0), key: prettyKey(b.key ?? ""), desc: b.description, group: groupOf(b.description) }))
            .filter(b => { const id = b.mods.join("+") + "+" + b.key; if (seen[id]) return false; seen[id] = true; return true; });
    }

    readonly property var visibleBinds: binds.filter(b => (!superOnly || b.mods.includes("SUPER"))
        && (query === "" || (b.desc + " " + b.mods.join(" ") + " " + b.key).toLowerCase().includes(query.toLowerCase())))
    readonly property var groups: groupOrder.map(g => ({ name: g, items: visibleBinds.filter(b => b.group === g) })).filter(g => g.items.length > 0)

    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-keys"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: Qt.rgba(0, 0, 0, Tokens.isLight ? 0.18 : 0.35)   // velo: el panel se lee sobre cualquier cosa

            MouseArea { anchors.fill: parent; onClicked: root.shown = false }

            Card {
                id: card
                frameRole: "panel"
                padding: 22
                anchors.centerIn: parent
                width: Math.min(win.width - 120, 1180)
                height: Math.min(win.height - 140, body.implicitHeight + head.implicitHeight + 2 * padding + 16)
                MouseArea { anchors.fill: parent }   // clics dentro no cierran

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 16

                    // ── Encabezado: título, pestañas, búsqueda ──
                    RowLayout {
                        id: head
                        Layout.fillWidth: true
                        spacing: 14
                        Text {
                            font.family: Tokens.displayFont; font.pixelSize: 22; font.weight: Font.Bold
                            color: Tokens.text
                            text: "ATAJOS"
                        }
                        Text {
                            font.family: Tokens.dataFont; font.pixelSize: 12
                            color: Tokens.textMuted
                            text: "// " + root.visibleBinds.length + " de " + root.binds.length
                        }
                        Item { Layout.fillWidth: true }
                        Repeater {
                            model: [{ label: "SUPER", on: true }, { label: "TODOS", on: false }]
                            Rectangle {
                                required property var modelData
                                readonly property bool active: root.superOnly === modelData.on
                                implicitWidth: tabTxt.implicitWidth + 20; implicitHeight: 28
                                radius: Tokens.innerRadius
                                color: active ? Tokens.accent : "transparent"
                                border.width: 1
                                border.color: active ? Tokens.accent : Tokens.border
                                Text {
                                    id: tabTxt
                                    anchors.centerIn: parent
                                    font.family: Tokens.dataFont; font.pixelSize: 12; font.weight: Font.Bold
                                    color: parent.active ? Tokens.surface : Tokens.text
                                    text: modelData.label
                                }
                                TapHandler { onTapped: root.superOnly = modelData.on }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                            }
                        }
                        Rectangle {
                            implicitWidth: 260; implicitHeight: 30
                            radius: Tokens.innerRadius
                            color: Tokens.panel
                            border.width: 1
                            border.color: search.activeFocus ? Tokens.accent2 : Tokens.border
                            TextInput {
                                id: search
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Tokens.dataFont; font.pixelSize: 13
                                color: Tokens.text
                                clip: true
                                focus: true
                                onTextChanged: root.query = text
                                Keys.onEscapePressed: root.shown = false
                                Keys.onTabPressed: root.superOnly = !root.superOnly
                                Component.onCompleted: forceActiveFocus()
                            }
                            Text {
                                visible: search.text === ""
                                anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 10 }
                                font.family: Tokens.fontFamily; font.pixelSize: 12
                                color: Tokens.textMuted
                                text: "Buscar… (Tab: SUPER/Todos)"
                            }
                        }
                    }

                    // ── Cuerpo: grupos en columnas ──
                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: body.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Flow {
                            id: body
                            width: parent.width
                            spacing: 14
                            readonly property int colW: Math.floor((width - 2 * spacing) / 3)

                            Repeater {
                                model: root.groups
                                Card {
                                    required property var modelData
                                    flat: true
                                    padding: 12
                                    width: body.colW
                                    implicitHeight: grp.implicitHeight + 2 * padding
                                    ColumnLayout {
                                        id: grp
                                        anchors { left: parent.left; right: parent.right }
                                        spacing: 7
                                        Text {
                                            font.family: Tokens.fontFamily; font.pixelSize: 13; font.weight: Font.Bold
                                            font.capitalization: Font.AllUppercase; font.letterSpacing: 1.5
                                            color: Tokens.accent
                                            text: modelData.name
                                        }
                                        Repeater {
                                            model: modelData.items
                                            RowLayout {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                spacing: 4
                                                Repeater {
                                                    model: modelData.mods.concat([modelData.key])
                                                    Rectangle {
                                                        required property string modelData
                                                        implicitWidth: chip.implicitWidth + 10; implicitHeight: 20
                                                        radius: Tokens.innerRadius
                                                        color: Tokens.surface
                                                        border.width: 1
                                                        border.color: modelData === "SUPER" ? Tokens.accent : Tokens.border
                                                        Text {
                                                            id: chip
                                                            anchors.centerIn: parent
                                                            font.family: Tokens.dataFont; font.pixelSize: 11
                                                            color: Tokens.text
                                                            text: modelData
                                                        }
                                                    }
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.leftMargin: 6
                                                    font.family: Tokens.fontFamily; font.pixelSize: 12
                                                    color: Tokens.textMuted
                                                    text: modelData.desc
                                                    elide: Text.ElideRight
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
        }
    }
}
