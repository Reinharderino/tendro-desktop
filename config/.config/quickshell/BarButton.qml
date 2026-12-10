// Botón de la barra: glifo (y texto opcional) con el hover del DS (text_muted al
// 12 %, como el @bg_alt de waybar). Lo usan todos los módulos clicables.
import QtQuick

Rectangle {
    id: b
    property string icon: ""
    property string label: ""
    property color fg: Tokens.text
    property int iconSize: 15
    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(int dir)   // +1 arriba, -1 abajo
    property string tooltip: ""
    readonly property bool hovered: hover.hovered
    property color hoverColor: Tokens.tokenColor("textMuted", 0.14)

    property int padX: 8
    implicitWidth: row.implicitWidth + padX * 2
    implicitHeight: parent ? parent.height : 28
    radius: Tokens.innerRadius
    color: hover.hovered ? hoverColor : "transparent"

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Text {
            visible: b.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            font.family: Tokens.iconFont
            font.pixelSize: b.iconSize
            color: b.fg
            text: b.icon
        }
        Text {
            visible: b.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            font.family: Tokens.dataFont   // valores (%, IP, volumen, reloj)
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }   // dígitos de ancho fijo: el reloj y los % no bailan
            color: b.fg
            text: b.label
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: b.clicked() }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: b.rightClicked() }
    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: b.middleClicked() }
    WheelHandler { onWheel: ev => b.scrolled(ev.angleDelta.y > 0 ? 1 : -1) }
    Tooltip { target: b; text: b.tooltip }
}
