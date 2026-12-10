// Menú de captura: tarjeta chica arriba al centro del monitor enfocado, con
// Área / Ventana / Pantalla / Texto (OCR al portapapeles) / Grabar (record.sh,
// segundo uso detiene) y un interruptor
// "Anotar" (satty). La captura la
// hace scripts/capture.sh, que guarda, copia y avisa con miniatura.
//   · SUPER+SHIFT+S o `qs ipc call capture toggle`. Esc o clic afuera cierran.
//   · Teclas: ←/→ o A·V·P·T·G eligen y disparan, Enter dispara la elegida,
//     N alterna Anotar.
// Los atajos directos (Print, SHIFT+Print, SUPER+Print) siguen sin pasar por acá.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool shown: false
    property bool annotate: false

    readonly property var modes: [
        { id: "area",   key: "A", icon: "\u{F0A6D}", label: "Área" },      // md-selection_drag
        { id: "window", key: "V", icon: "\u{F05AF}", label: "Ventana" },   // md-window_maximize
        { id: "screen", key: "P", icon: "\u{F0379}", label: "Pantalla" },  // monitor
        { id: "text",   key: "T", icon: "\u{F113A}", label: "Texto" },     // md-ocr
        { id: "record", key: "G", icon: "\u{F044A}", label: "Grabar" }     // md-record_rec
    ]

    IpcHandler {
        target: "capture"
        function toggle(): void { root.shown = !root.shown }
        function close(): void { root.shown = false }
    }

    function shoot(mode) {
        shown = false;
        // Texto (OCR) y Grabar no guardan imagen: Anotar no aplica.
        const dir = Quickshell.env("HOME") + "/.config/hypr/scripts/";
        Quickshell.execDetached(mode === "record" ? [dir + "record.sh", "area"]
                              : mode === "text" ? [dir + "capture.sh", mode]
                              : [dir + "capture.sh", mode, annotate ? "edit" : "save"]);
    }

    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-capture"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"
            property int current: 0

            // Sin velo oscuro: lo que se va a capturar tiene que verse tal cual.
            // El fondo transparente igual recibe el clic para cerrar.
            MouseArea { anchors.fill: parent; onClicked: root.shown = false }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: ev => {
                    const n = root.modes.length;
                    if (ev.key === Qt.Key_Escape) root.shown = false;
                    else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_H) win.current = (win.current + n - 1) % n;
                    else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_L || ev.key === Qt.Key_Tab) win.current = (win.current + 1) % n;
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) root.shoot(root.modes[win.current].id);
                    else if (ev.key === Qt.Key_N) root.annotate = !root.annotate;
                    else {
                        const m = root.modes.find(x => x.key === ev.text.toUpperCase());
                        if (!m) return;
                        root.shoot(m.id);
                    }
                    ev.accepted = true;
                }
            }

            Card {
                id: card
                anchors.horizontalCenter: parent.horizontalCenter
                y: Tokens.barTotal + 16
                width: row.implicitWidth + padding * 2
                height: row.implicitHeight + padding * 2
                padding: 10
                stripeColor: "transparent"
                MouseArea { anchors.fill: parent }   // el clic en la tarjeta no cierra

                Row {
                    id: row
                    spacing: 8

                    Repeater {
                        model: root.modes
                        Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property bool sel: win.current === index
                            width: 104; height: 84
                            radius: Tokens.innerRadius
                            color: sel ? Tokens.accent2 : Tokens.tokenColor("text", th.hovered ? 0.10 : 0.05)
                            Column {
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Tokens.iconFont; font.pixelSize: 28
                                    color: tile.sel ? Tokens.surface : Tokens.text
                                    text: tile.modelData.icon
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                                    color: tile.sel ? Tokens.surface : Tokens.text
                                    text: tile.modelData.label
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Tokens.fontFamily; font.pixelSize: 11
                                    color: tile.sel ? Tokens.surface : Tokens.textMuted
                                    text: tile.modelData.key
                                }
                            }
                            HoverHandler { id: th; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) win.current = tile.index }
                            TapHandler { onTapped: root.shoot(tile.modelData.id) }
                        }
                    }

                    // Separador y el interruptor de anotar.
                    Rectangle { width: 1; height: 64; anchors.verticalCenter: parent.verticalCenter; color: Tokens.tokenColor("textMuted", 0.35) }

                    Rectangle {
                        width: 104; height: 84
                        radius: Tokens.innerRadius
                        color: root.annotate ? Tokens.tokenColor("accent2", 0.22) : Tokens.tokenColor("text", ah.hovered ? 0.10 : 0.05)
                        border.width: root.annotate ? 2 : 0
                        border.color: Tokens.accent2
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.family: Tokens.iconFont; font.pixelSize: 28
                                color: root.annotate ? Tokens.accent2 : Tokens.text
                                text: "\u{F03EB}"   // pencil
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                                color: Tokens.text
                                text: root.annotate ? "Anotar: sí" : "Anotar: no"
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.family: Tokens.fontFamily; font.pixelSize: 11
                                color: Tokens.textMuted
                                text: "N"
                            }
                        }
                        HoverHandler { id: ah; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.annotate = !root.annotate }
                    }
                }
            }
        }
    }
}
