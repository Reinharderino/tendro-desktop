// (Fader y no Slider: el nombre choca con QtQuick.Controls si algún archivo lo importa.)
// Barra arrastrable con la misma gramática que la del OSD (canal text_muted al
// 25 %, relleno acento, radio del tema). Sin QtQuick.Controls: su estilo no
// sigue a los tokens y pisarlo cuesta más que estas líneas.
import QtQuick

Item {
    id: s
    property real value: 0          // 0..1
    property bool dimmed: false     // mute: relleno gris en vez de acento
    signal moved(real v)
    implicitHeight: 18

    function set(px) { s.moved(Math.max(0, Math.min(1, px / width))) }

    // hud: segmentos en vez de canal continuo (el tirador se oculta: el segmento
    // accent2 marca el nivel).
    Segments {
        visible: Tokens.segmented
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 12
        value: s.value; dimmed: s.dimmed
    }
    Rectangle {
        visible: !Tokens.segmented
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 6
        radius: Math.min(3, Tokens.innerRadius)
        color: Tokens.tokenColor("textMuted", 0.25)
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, s.value))
            height: parent.height
            radius: parent.radius
            color: s.dimmed ? Tokens.textMuted : Tokens.accent
        }
    }
    // Tirador cuadrado con borde del tema: se lee como tarjeta, no como bolita Material.
    Rectangle {
        visible: !Tokens.segmented
        x: Math.max(0, Math.min(s.width - width, s.width * s.value - width / 2))
        anchors.verticalCenter: parent.verticalCenter
        width: 12; height: 16
        radius: Math.min(3, Tokens.innerRadius)
        color: Tokens.surface
        border.width: 2
        border.color: s.dimmed ? Tokens.textMuted : Tokens.accent
    }
    TapHandler { onTapped: ev => s.set(ev.position.x) }
    DragHandler {
        target: null
        xAxis.enabled: true; yAxis.enabled: false
        onCentroidChanged: if (active) s.set(centroid.position.x)
    }
    WheelHandler { onWheel: ev => s.moved(Math.max(0, Math.min(1, s.value + (ev.angleDelta.y > 0 ? 0.05 : -0.05)))) }
}
