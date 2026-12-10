// Menú de sesión: overlay a pantalla completa en el monitor enfocado, con una
// tarjeta por acción. Reemplaza al desplegable de energía de la barra.
//   · Se abre con SUPER+ESC, con el botón de energía de la barra o con
//     `qs ipc call session toggle`. Esc o clic en el fondo lo cierran.
//   · Teclado: ←/→ (o h/l) mueven, Enter activa, y cada tarjeta tiene su letra.
//   · Cerrar sesión, Reiniciar y Apagar piden confirmación: el primer toque
//     arma la tarjeta y el segundo (dentro de 3 s) la ejecuta.
// Sin Hibernar: logind dice CanHibernate=na (swap en zram, no hay dónde volcar
// la RAM). ponytail: si algún día hay swap en disco, es una entrada más.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    readonly property var actions: [
        { key: "L", icon: "\u{F033E}", label: "Bloquear",       confirm: false, cmd: ["qs", "ipc", "call", "lock", "lock"] },
        { key: "S", icon: "\u{F04B2}", label: "Suspender",      confirm: false, cmd: ["systemctl", "suspend"] },
        // Con config Lua, `hyprctl dispatch X` evalúa X como Lua (ver themes/*.lua).
        { key: "E", icon: "\u{F0343}", label: "Cerrar sesión",  confirm: true,  cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { key: "R", icon: "\u{F0709}", label: "Reiniciar",      confirm: true,  cmd: ["systemctl", "reboot"] },
        { key: "P", icon: "\u{F0425}", label: "Apagar",         confirm: true,  cmd: ["systemctl", "poweroff"] }
    ]

    IpcHandler {
        target: "session"
        function toggle(): void { Session.menu = !Session.menu }
        function close(): void { Session.menu = false }
    }

    LazyLoader {
        active: Session.menu

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-session"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            property int current: 0
            property int armed: -1   // índice armado esperando confirmación

            function activate(i) {
                const a = root.actions[i];
                current = i;
                if (a.confirm && armed !== i) { armed = i; disarm.restart(); return; }
                Session.menu = false;
                Quickshell.execDetached(a.cmd);
            }
            Timer { id: disarm; interval: 3000; onTriggered: win.armed = -1 }

            // Velo: deja ver el blur del layer_rule (qs-session) pero apaga el fondo.
            Rectangle {
                anchors.fill: parent
                color: Tokens.tokenColor("bg", 0.55)
                // MouseArea y no TapHandler: los handlers no se tapan entre sí y el
                // clic en una tarjeta también cerraba el menú, así que la primera
                // pulsación de Reiniciar/Apagar (la que arma) lo cerraba sin confirmar.
                MouseArea { anchors.fill: parent; onClicked: Session.menu = false }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: ev => {
                    const n = root.actions.length;
                    if (ev.key === Qt.Key_Escape) Session.menu = false;
                    else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_H) { win.current = (win.current + n - 1) % n; win.armed = -1; }
                    else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) { win.current = (win.current + 1) % n; win.armed = -1; }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) win.activate(win.current);
                    else {
                        const i = root.actions.findIndex(a => a.key === ev.text.toUpperCase());
                        if (i < 0) return;
                        win.activate(i);
                    }
                    ev.accepted = true;
                }

                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: 18

                    Repeater {
                        model: root.actions

                        Card {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property bool sel: win.current === index
                            readonly property bool arm: win.armed === index
                            width: 150; height: 170
                            padding: 0
                            stripeColor: "transparent"
                            scale: sel ? 1.06 : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            // Relleno de selección: acento2 normal, acento (baliza) si está armada.
                            Rectangle {
                                anchors.fill: parent
                                radius: Tokens.shape.radius
                                visible: tile.sel || tile.arm
                                color: tile.arm ? Tokens.accent : Tokens.accent2
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 10
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Tokens.iconFont
                                    font.pixelSize: 44
                                    color: tile.sel || tile.arm ? Tokens.surface : Tokens.text
                                    text: tile.modelData.icon
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 17
                                    font.weight: Font.DemiBold
                                    color: tile.sel || tile.arm ? Tokens.surface : Tokens.text
                                    text: tile.arm ? "¿Seguro?" : tile.modelData.label
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 12
                                    color: tile.sel || tile.arm ? Tokens.surface : Tokens.textMuted
                                    text: tile.arm ? "otra vez para confirmar" : tile.modelData.key
                                }
                            }

                            HoverHandler {
                                cursorShape: Qt.PointingHandCursor
                                onHoveredChanged: if (hovered && win.current !== tile.index) { win.current = tile.index; win.armed = -1; }
                            }
                            MouseArea { anchors.fill: parent; onClicked: win.activate(tile.index) }   // acepta el clic: no llega al velo
                        }
                    }
                }
            }
        }
    }
}
