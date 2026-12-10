// Menú desplegable del DS (reemplaza los GtkMenu .xml de waybar): una tarjeta con
// una fila por entrada, debajo del ítem que lo abre. Se cierra al elegir, con
// clic afuera (HyprlandFocusGrab) o al sacar el mouse de la tarjeta (tras 400 ms;
// si nunca entró, se queda hasta el clic afuera).
// Uso: Menu { id: m; anchorItem: boton; entries: [{ label, icon?, run }] } ... m.open()
// Campos opcionales por entrada: separator, image (ruta de ícono, la bandeja),
// enabled (false = atenuada), checked, keep (no cierra al tocar: submenús).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

PopupWindow {
    id: menu
    property Item anchorItem
    property var entries: []
    function open() { visible = true }

    anchor.item: anchorItem
    anchor.rect.y: anchorItem ? anchorItem.height + 6 : 0
    color: "transparent"
    visible: false
    implicitWidth: card.width + card.shadowMargin * 2
    implicitHeight: card.height + card.shadowMargin * 2

    HyprlandFocusGrab { windows: [menu]; active: menu.visible; onCleared: menu.visible = false }
    HoverHandler {
        onHoveredChanged: hovered ? leave.stop() : (menu.visible && leave.restart())
    }
    Timer { id: leave; interval: 400; onTriggered: menu.visible = false }

    Card {
        id: card
        x: 2; y: 2
        width: Math.max(180, col.implicitWidth + padding * 2)
        height: col.implicitHeight + padding * 2
        padding: 6
        stripeColor: "transparent"
        Column {
            id: col
            width: parent.width
            Repeater {
                model: menu.entries
                Rectangle {
                    required property var modelData
                    width: col.width
                    implicitWidth: r.implicitWidth + 20
                    height: modelData.separator ? 9 : 30
                    radius: Tokens.innerRadius
                    readonly property bool active: !modelData.separator && modelData.enabled !== false
                    opacity: modelData.enabled === false ? 0.45 : 1
                    color: active && h.hovered ? Tokens.accent : "transparent"
                    Rectangle {
                        visible: parent.modelData.separator === true
                        anchors.centerIn: parent
                        width: parent.width - 8; height: 1
                        color: Tokens.tokenColor("textMuted", 0.4)
                    }
                    Row {
                        id: r
                        visible: !parent.modelData.separator
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        spacing: 10
                        IconImage {
                            visible: !!parent.parent.modelData.image
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 16
                            source: parent.parent.modelData.image ?? ""
                        }
                        Text {
                            visible: !!parent.parent.modelData.icon || parent.parent.modelData.checked === true
                            font.family: Tokens.iconFont
                            font.pixelSize: 15
                            color: h.hovered ? Tokens.surface : Tokens.text
                            text: parent.parent.modelData.checked === true ? "\u{F012C}" : (parent.parent.modelData.icon ?? "")   // md-check
                        }
                        Text {
                            font.family: Tokens.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            color: h.hovered ? Tokens.surface : Tokens.text
                            text: parent.parent.modelData.label ?? ""
                        }
                    }
                    HoverHandler { id: h }
                    TapHandler {
                        enabled: parent.active
                        onTapped: { if (!parent.modelData.keep) menu.visible = false; parent.modelData.run() }
                    }
                }
            }
        }
    }
}
