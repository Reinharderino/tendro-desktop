// Fila del OSD (icono + nombre del dispositivo + % + barra). La usan la ventana
// propia de Osd.qml (barra waybar) y el notch (barra de Quickshell).
import QtQuick
import Quickshell.Services.Pipewire

Item {
    id: root
    property bool micMode: false
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property real level: micMode ? 0 : Math.min(1, sink?.audio?.volume ?? 0)
    readonly property bool muted: micMode ? (source?.audio?.muted ?? false) : (sink?.audio?.muted ?? false)
    PwObjectTracker { objects: [root.sink, root.source] }

Row {
    anchors.fill: parent
    spacing: 12

    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        font.family: Tokens.iconFont
        font.pixelSize: 24
        color: root.muted ? Tokens.accent2 : Tokens.text
        // nf-md: volume_high/medium/low/off, microphone/off
        text: root.micMode ? (root.muted ? "\u{F036D}" : "\u{F036C}")
            : root.muted || root.level === 0 ? "\u{F075F}"
            : root.level < 0.34 ? "\u{F057F}"
            : root.level < 0.67 ? "\u{F0580}" : "\u{F057E}"
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 28 - 12
        spacing: 6

        Item {
            width: parent.width; height: label.height
            Text {
                id: label
                font.family: Tokens.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1.5
                color: Tokens.text
                text: root.micMode ? "Micrófono" : (root.sink?.description || root.sink?.nickname || "Volumen")
                elide: Text.ElideRight
                width: parent.width - pct.width - 8
            }
            Text {
                id: pct
                anchors.right: parent.right
                font.family: Tokens.dataFont
                font.pixelSize: 15
                font.weight: Font.Bold
                color: root.muted ? Tokens.accent2 : Tokens.text
                text: root.muted ? "MUTE" : root.micMode ? "ON" : Math.round(root.level * 100) + "%"
            }
        }

        // Barra: canal = text_muted al 25 %, relleno = acento. Borde duro
        // (radio del tema), sin gradiente: misma gramática que la tarjeta.
        Segments {
            visible: !root.micMode && Tokens.segmented
            width: parent.width; height: 12
            value: root.level; dimmed: root.muted
        }
        Rectangle {
            visible: !root.micMode && !Tokens.segmented
            width: parent.width; height: 6
            radius: Math.min(3, Tokens.innerRadius)
            color: Tokens.tokenColor("textMuted", 0.25)
            Rectangle {
                width: parent.width * root.level
                height: parent.height
                radius: parent.radius
                color: root.muted ? Tokens.textMuted : Tokens.accent
                Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
            }
        }
    }
}
}
