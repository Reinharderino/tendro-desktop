// Toggle rápido del dashboard: encendido = relleno acento + texto surface,
// apagado = sólo borde. Mismo par que los botones de acción de las notificaciones.
import QtQuick

Rectangle {
    id: t
    property string icon
    property string label
    property string sub: ""
    property bool on: false
    property bool available: true
    // more: flecha a la derecha que abre una página de detalle (moreClicked);
    // el resto del tile sigue siendo el interruptor.
    property bool more: false
    signal clicked()
    signal moreClicked()

    implicitHeight: 58
    opacity: available ? 1 : 0.4
    radius: Tokens.innerRadius
    // Capa suave: el toggle apagado es un relleno leve, no una caja con borde
    // (ya vive dentro de un panel; dos contornos anidados son ruido).
    // hud: el encendido NO se rellena de acento (texto oscuro siempre legible): tinte
    // leve + borde de acento + esquina con franjas diagonales (hazardCorner).
    readonly property bool hudStyle: Tokens.hud
    readonly property color fg: on && !hudStyle ? Tokens.surface : Tokens.text
    readonly property color fgMuted: on && !hudStyle ? Tokens.surface : Tokens.textMuted
    color: hudStyle ? (on ? Tokens.surface : hover.hovered && available ? Tokens.surface : Tokens.panel)
         : on ? Tokens.accent
         : Tokens.soft ? Tokens.tokenColor("text", hover.hovered && available ? 0.10 : 0.06)
         : (hover.hovered && available ? Tokens.tokenColor("textMuted", 0.12) : "transparent")
    border.width: hudStyle ? (on ? 2 : 1) : Tokens.soft ? 0 : Math.max(1, Tokens.shape.border - 1)
    border.color: hudStyle ? (on ? Tokens.accent : Tokens.border)
                : on ? Tokens.accent : Tokens.tokenColor(Tokens.shape.borderColor)

    // Barra lateral de estado (hud, encendido).
    Rectangle {
        visible: t.hudStyle && t.on
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: 4
        color: Tokens.accent
    }
    // Esquina de peligro (hud, encendido): triángulo arriba-der con franjas a 45°.
    Canvas {
        id: hazardCorner
        visible: t.hudStyle && t.on
        anchors { top: parent.top; right: parent.right; margins: 1 }
        width: 20; height: 20
        property color c: Tokens.accent
        onCChanged: requestPaint()
        onVisibleChanged: requestPaint()
        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.save();
            g.beginPath(); g.moveTo(0, 0); g.lineTo(width, 0); g.lineTo(width, height); g.closePath(); g.clip();
            g.strokeStyle = c; g.lineWidth = 3;
            for (let i = -height; i < width + height; i += 7) {
                g.beginPath(); g.moveTo(i, 0); g.lineTo(i + height, height); g.stroke();
            }
            g.restore();
        }
    }

    Row {
        anchors.fill: parent
        anchors.margins: 10
        anchors.leftMargin: t.hudStyle ? 14 : 10
        spacing: 10
        Text {
            anchors.verticalCenter: parent.verticalCenter
            font.family: Tokens.iconFont
            font.pixelSize: 20
            color: t.fg
            text: t.icon
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (t.more ? 80 : 40)
            Text {
                width: parent.width
                font.family: Tokens.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1
                color: t.fg
                text: t.label
                elide: Text.ElideRight
            }
            Text {
                visible: t.sub !== "" || t.hudStyle
                width: parent.width
                font.pixelSize: 12
                font.features: { "tnum": 1 }
                font.family: t.hudStyle ? Tokens.dataFont : Tokens.fontFamily
                color: t.fgMuted
                textFormat: Text.StyledText
                // hud: estado explícito [ON]/[OFF] delante del detalle.
                text: t.hudStyle
                    ? "<b><font color=\"" + (t.on ? Tokens.accent : Tokens.textMuted) + "\">" + (t.on ? "[ON]" : "[OFF]") + "</font></b>"
                      + (t.sub !== "" ? "  " + t.sub : "")
                    : t.sub
                elide: Text.ElideRight
            }
        }
    }
    HoverHandler { id: hover }
    TapHandler {
        enabled: t.available
        onTapped: ev => t.more && ev.position.x > t.width - 40 ? t.moreClicked() : t.clicked()
    }
    Rectangle {   // separador de la zona de la flecha
        visible: t.more
        x: t.width - 40; width: 1
        anchors { top: parent.top; bottom: parent.bottom; margins: 12 }
        color: t.on && !t.hudStyle ? Tokens.tokenColor("surface", 0.35) : Tokens.tokenColor("textMuted", 0.3)
    }
    Text {
        visible: t.more
        x: t.width - 40; width: 40
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        font.family: Tokens.iconFont
        font.pixelSize: 18
        color: t.fgMuted
        text: "\u{F0142}" // chevron_right
    }
}
