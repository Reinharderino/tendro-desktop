// Visualizador de audio en la barra: barras espejadas (crecen desde el centro) con
// el acento del tema, degradé hacia accent2 en los picos. Aparece con animación sólo
// mientras algo suena (Cava.active). Clic = play/pausa, derecho = dashboard
// (reproductor), rueda = siguiente/anterior. Datos: Cava.qml.
import QtQuick
import Quickshell

Item {
    id: viz
    readonly property bool shown: Cava.active
    readonly property int barW: 3
    readonly property int gap: 2
    readonly property int fullWidth: Cava.count * (barW + gap) - gap + 16
    readonly property bool hovered: hov.hovered

    height: parent ? parent.height : 28
    implicitWidth: shown ? fullWidth : 0
    width: implicitWidth
    visible: width > 0
    opacity: shown ? 1 : 0
    clip: true
    Behavior on implicitWidth { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: 240 } }

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 3; anchors.bottomMargin: 3
        radius: Tokens.innerRadius
        color: hov.hovered ? Tokens.tokenColor("textMuted", 0.14) : "transparent"
    }

    Row {
        id: bars
        anchors.centerIn: parent
        spacing: viz.gap
        readonly property real maxH: viz.height - 12

        Repeater {
            model: Cava.count
            Rectangle {
                required property int index
                readonly property real v: Cava.values[index] ?? 0
                anchors.verticalCenter: parent.verticalCenter
                width: viz.barW
                height: Math.max(2, v * bars.maxH)
                radius: width / 2
                color: Qt.rgba(Tokens.accent.r + (Tokens.accent2.r - Tokens.accent.r) * v * v,
                               Tokens.accent.g + (Tokens.accent2.g - Tokens.accent.g) * v * v,
                               Tokens.accent.b + (Tokens.accent2.b - Tokens.accent.b) * v * v,
                               0.55 + 0.45 * v)
                Behavior on height { NumberAnimation { duration: 50 } }
            }
        }
    }

    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Media.player?.togglePlaying() }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: Quickshell.execDetached(["qs", "ipc", "call", "dashboard", "toggle"]) }
    WheelHandler {
        onWheel: ev => {
            const p = Media.player;
            if (!p) return;
            if (ev.angleDelta.y > 0) { if (p.canGoPrevious) p.previous(); }
            else if (p.canGoNext) p.next();
        }
    }
    Tooltip {
        target: viz
        text: Media.player ? ((Media.player.trackArtist ? Media.player.trackArtist + " — " : "") + (Media.player.trackTitle ?? ""))
                             + "\nClic: play/pausa · rueda: anterior/siguiente" : ""
    }
}
