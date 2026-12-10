// Tarjeta del design system: superficie + borde + barra de acento + sombra,
// todo según Tokens.shape del tema activo. Es la pieza común del OSD, las
// notificaciones y el dashboard; el contenido va como hijo (default property).
// La sombra vive FUERA del rect: quien la usa tiene que dejarle margen
// (shadowMargin), igual que el margin de .notification en swaync.
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: card
    default property alias content: inner.data
    property int padding: 12
    property color stripeColor: Tokens.accent
    // < 1 en los temas con blur (goretex, parkrat, sub-bass): la superficie deja ver
    // el blur del layer_rule, igual que el alpha(@surface, 0.88) de waybar.
    property real surfaceAlpha: Tokens.shape.surfaceAlpha ?? 1
    // bare: sólo el layout (padding, barra de acento). Para contenido que ya vive
    // dentro de otra tarjeta, como una notificación dentro del notch.
    property bool bare: false
    // flat: panel dentro de otra tarjeta (secciones del dashboard en el notch):
    // sin sombra ni borde, un tinte leve de text. Nunca tarjeta sobre tarjeta.
    property bool flat: false

    // Rol para la capa de marco externo (FrameLayer, estilo skin de Aston): "panel",
    // "notification", "osd"... shapes.json -> <forma>.frame.<rol> decide si lleva y cuál.
    property string frameRole: ""
    readonly property var frameSpec: bare || flat || frameRole === "" ? null : ((Tokens.shape.frame ?? {})[frameRole] ?? null)
    readonly property int frameOut: frameSpec ? (frameSpec.outset ?? 7) : 0
    readonly property var sh: Tokens.shape.shadow
    // Capa hud: marco con bisel 45° (arriba-izq y abajo-der). Sólo el MARCO se corta;
    // el contenido no se recorta (padding >= bisel en la práctica).
    // Paneles internos (flat) en hud: bisel chico (innerBevel), sin sombra.
    readonly property int bevel: bare ? 0 : flat ? (Tokens.hud ? (Tokens.shape.innerBevel ?? 0) : 0) : Tokens.bevel
    readonly property bool elevated: beveled && !flat
    // Media línea de trazo: el borde del marco biselado queda dentro de la tarjeta.
    // (En la tarjeta y no en el ShapePath: los PathLine hijos no ven sus propiedades.)
    readonly property real hs: (flat ? 1 : Tokens.shape.border) / 2
    readonly property bool beveled: bevel > 0
    // Margen que necesita la sombra hacia cada lado, para dimensionar la ventana.
    readonly property int shadowMargin: bare || flat ? 0 : Math.max(Math.max(Math.abs(sh.x), Math.abs(sh.y)) + sh.blur, frameOut + 2)

    // Sombra dura: un rect sólido desplazado (blur 0).
    Rectangle {
        visible: card.sh.blur === 0 && !card.bare && !card.flat && !card.beveled
        x: card.sh.x; y: card.sh.y
        width: card.width; height: card.height
        radius: Tokens.shape.radius
        color: Tokens.tokenColor(card.sh.color, card.sh.alpha)
    }
    // Glow difuso (blur > 0).
    RectangularShadow {
        visible: card.sh.blur > 0 && !card.bare && !card.flat && !card.beveled
        anchors.fill: body
        offset: Qt.vector2d(card.sh.x, card.sh.y)
        blur: card.sh.blur
        radius: Tokens.shape.radius
        color: Tokens.tokenColor(card.sh.color, card.sh.alpha)
    }

    // ── Capa de marco externo (por fuera del borde, detrás de la tarjeta) ──
    FrameLayer {
        visible: card.frameSpec !== null
        z: 1   // sobre la sombra de la tarjeta (el anillo queda fuera de la tarjeta: no tapa contenido)
        spec: card.frameSpec ?? ({})
        bevel: card.bevel
        anchors.fill: parent
        anchors.margins: -card.frameOut
    }

    // ── Marco biselado (hud): relleno + borde fino + sombra suave que sigue el bisel ──
    Shape {
        id: frame
        visible: card.beveled
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: card.elevated && card.sh.blur > 0
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Tokens.tokenColor(card.sh.color, card.sh.alpha)
            shadowBlur: 1.0
            blurMax: Math.max(1, card.sh.blur)
            shadowHorizontalOffset: card.sh.x
            shadowVerticalOffset: card.sh.y
            autoPaddingEnabled: true
        }
        ShapePath {
            fillColor: card.flat ? Tokens.panel : Tokens.tokenColor("surface", card.surfaceAlpha)
            strokeColor: card.flat ? Tokens.tokenColor("border", 0.9)
                                   : Tokens.tokenColor(Tokens.shape.borderColor, Tokens.shape.borderAlpha ?? 1)
            strokeWidth: card.flat ? 1 : Tokens.shape.border
            joinStyle: ShapePath.MiterJoin
            startX: card.bevel + card.hs; startY: card.hs
            PathLine { x: card.width - card.hs; y: card.hs }
            PathLine { x: card.width - card.hs; y: card.height - card.bevel - card.hs }
            PathLine { x: card.width - card.bevel - card.hs; y: card.height - card.hs }
            PathLine { x: card.hs; y: card.height - card.hs }
            PathLine { x: card.hs; y: card.bevel + card.hs }
            PathLine { x: card.bevel + card.hs; y: card.hs }
        }
    }
    // Escuadras de acento en las esquinas rectas (arriba-der y abajo-izq): marca HUD.
    // Escuadras: Bracket.qml (archivo propio; el inline component no carga en este Quickshell).
    // Línea de acento superior (tarjetas elevadas): tramo ámbar + marcas, sobre el borde.
    Row {
        visible: card.elevated && (Tokens.shape.accentLine ?? false) && card.width > 120
        x: card.bevel + 10; y: 0
        spacing: 4
        Rectangle { width: Math.min(140, card.width * 0.3); height: 3; color: Tokens.accent }
        Repeater { model: 4; Rectangle { width: 7; height: 3; color: Tokens.tokenColor("accent", 0.55) } }
    }
    // Tic de acento lateral (paneles internos): marca de sección, a la izquierda.
    Rectangle {
        visible: card.flat && card.beveled && (Tokens.shape.accentLine ?? false) && card.height > 30
        x: 0; y: card.bevel + 6
        width: 3; height: Math.min(18, card.height - card.bevel - 12)
        color: Tokens.accent
    }
    Bracket { visible: card.elevated && (Tokens.shape.brackets ?? false) && card.height > 40
              anchors { top: parent.top; right: parent.right; margins: 4 } }
    Bracket { visible: card.elevated && (Tokens.shape.brackets ?? false) && card.height > 40
              flipX: true; flipY: true
              anchors { bottom: parent.bottom; left: parent.left; margins: 4 } }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: card.flat ? Tokens.innerRadius + 2 : Tokens.shape.radius
        color: card.bare || card.beveled ? "transparent" : card.flat ? Tokens.tokenColor("text", 0.05) : Tokens.tokenColor("surface", card.surfaceAlpha)
        border.width: card.bare || card.flat || card.beveled ? 0 : Tokens.shape.border
        border.color: Tokens.tokenColor(Tokens.shape.borderColor, Tokens.shape.borderAlpha ?? 1)
        clip: true

        Rectangle {
            visible: Tokens.shape.stripe > 0
            width: Tokens.shape.stripe
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            color: card.stripeColor
        }

        Item {
            id: inner
            anchors.fill: parent
            anchors.margins: card.padding
            anchors.leftMargin: card.padding + Tokens.shape.stripe
        }
    }
}
