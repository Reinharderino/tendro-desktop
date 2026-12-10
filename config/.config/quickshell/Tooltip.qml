// Tooltip del DS para la barra (el tooltip-format de waybar): tarjeta chica debajo
// del ítem tras 450 ms de hover, o ENCIMA si la ventana va pegada abajo (dock).
// Uso: Tooltip { target: algo; text: "..." }
// `target` necesita exponer `hovered` (BarButton lo hace).
import QtQuick
import Quickshell

PopupWindow {
    id: tip
    property Item target
    property string text: ""
    readonly property bool want: (target?.hovered ?? false) && text !== ""
    // Abajo no hay lugar en el dock: el compositor corría el popup sobre el
    // cursor, el ítem perdía el hover y el tooltip se cerraba en el acto (en loop).
    readonly property var win: target ? target.QsWindow.window : null
    readonly property bool above: (win?.anchors?.bottom ?? false) && !(win?.anchors?.top ?? false)

    anchor.item: target
    // Encima: punto de anclaje en el borde superior, centrado, y gravedad hacia
    // arriba (crece desde ahí): sin depender del alto del popup.
    // Encima, el popup entero (con su borde de sombra transparente) termina 4 px
    // ARRIBA del ítem: nada de solaparlo. Antes se bajaba el anclaje para pegar la
    // tarjeta y el borde pisaba el botón; aunque la máscara está vacía, Hyprland le
    // daba el puntero al popup al mapearse (leave al dock ~40 ms después, sin mover
    // el mouse) y el clic caía en la ventana de abajo. Medido 2026-11-30.
    anchor.rect.y: !target ? 0 : above ? -4 : target.height + 8
    anchor.rect.x: !target ? 0 : above ? 0 : (target.width - implicitWidth) / 2
    anchor.rect.width: above && target ? target.width : 0
    anchor.rect.height: above ? 1 : 0
    anchor.edges: above ? Edges.Top : Edges.Top | Edges.Left
    anchor.gravity: above ? Edges.Top : Edges.Bottom | Edges.Right
    color: "transparent"
    visible: false
    // Región de entrada vacía: el tooltip no recibe el mouse. Si no, su borde de
    // sombra le roba el hover al ítem y el tooltip parpadea abriendo y cerrando.
    mask: Region {}
    implicitWidth: card.width + card.shadowMargin * 2
    implicitHeight: card.height + card.shadowMargin * 2

    onWantChanged: want ? delay.restart() : (delay.stop(), visible = false)
    Timer { id: delay; interval: 450; onTriggered: tip.visible = true }

    Card {
        id: card
        x: 2; y: 2
        width: Math.min(420, label.implicitWidth + padding * 2)
        height: label.implicitHeight + padding * 2
        padding: 8
        stripeColor: "transparent"
        Text {
            id: label
            width: Math.min(implicitWidth, 420 - 16)
            wrapMode: Text.Wrap
            font.family: Tokens.fontFamily
            font.pixelSize: 13
            color: Tokens.text
            text: tip.text
        }
    }
}
