// Barra segmentada (capa hud): bloques rectos de 9 px con hueco de 3, 12 px de alto; llenos =
// acento, el último lleno = accent2 (marca de nivel), vacíos = token track (#E2E8F0 en hud).
// La usan Fader.qml y OsdContent.qml cuando Tokens.segmented.
import QtQuick

Item {
    id: seg
    property real value: 0          // 0..1
    property bool dimmed: false
    readonly property int segW: 9
    readonly property int gap: 3
    readonly property int count: Math.max(4, Math.floor((width + gap) / (segW + gap)))
    readonly property int filled: Math.round(Math.max(0, Math.min(1, value)) * count)
    implicitHeight: 12

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: seg.gap
        Repeater {
            model: seg.count
            Rectangle {
                required property int index
                width: seg.segW; height: seg.height
                color: index >= seg.filled ? Tokens.track
                     : seg.dimmed ? Tokens.textMuted
                     : index === seg.filled - 1 ? Tokens.accent2 : Tokens.accent
                Behavior on color { ColorAnimation { duration: 80 } }
            }
        }
    }
}
