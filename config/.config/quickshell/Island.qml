// Contenedor de un grupo de módulos. En temas "islands" es una tarjeta flotante
// (Card, con el alpha del tema); en temas "solid" la franja la pinta Bar.qml y
// esto es sólo un Row transparente.
// Si Bar.qml le da menos ancho que su contenido (monitor angosto), el contenido se
// recorta por la derecha DENTRO del borde: la sombra de la tarjeta queda intacta.
import QtQuick

Item {
    id: isl
    default property alias content: row.data
    property bool forceFloating: false   // dock inferior: tarjeta aunque el tema sea solid
    property bool clipContent: true      // dock: false, los iconos magnificados crecen hacia arriba
    // Rol de la capa de marco externo (FrameLayer vía Card): "bar", "dock"...
    property string frameRole: ""
    readonly property int frameOut: card.frameOut
    readonly property bool floating: forceFloating || Tokens.bar.style === "islands"
    readonly property int inset: floating ? 6 + Tokens.shape.border : 4
    implicitWidth: row.implicitWidth + inset * 2

    Card {
        id: card
        frameRole: isl.floating ? isl.frameRole : ""
        visible: isl.floating
        anchors.fill: parent
        padding: 0
        surfaceAlpha: Tokens.bar.alpha ?? 1
        // La barra de acento lateral es de las notificaciones, no de la barra.
        stripeColor: "transparent"
    }
    Item {
        anchors.fill: parent
        anchors.leftMargin: isl.inset
        anchors.rightMargin: isl.inset
        clip: isl.clipContent
        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            height: isl.height - (isl.floating ? Tokens.shape.border * 2 + 4 : 0)
            spacing: 0
        }
    }
}
