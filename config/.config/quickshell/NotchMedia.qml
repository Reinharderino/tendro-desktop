// Vista "hover" del notch: ventana activa entera (icono, clase, título) y el
// reproductor (carátula, anterior/play/siguiente, posición con seek).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

ColumnLayout {
    id: root
    required property var win          // HyprlandToplevel activo de este monitor o null
    readonly property string winTitle: win ? (win.title ?? "") : ""
    readonly property var player: Media.player
    spacing: 12

    // Ventana activa: icono de la app, título entero y clase.
    RowLayout {
        visible: root.winTitle !== ""
        Layout.fillWidth: true
        spacing: 10
        IconImage {
            implicitSize: 28
            Layout.alignment: Qt.AlignTop
            source: Quickshell.iconPath(DesktopEntries.heuristicLookup(root.win?.wayland?.appId ?? "")?.icon
                                        ?? root.win?.wayland?.appId ?? "", "application-x-executable")
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Caption { text: root.win?.wayland?.appId ?? root.win?.lastIpcObject?.class ?? "" }
            Text {
                Layout.fillWidth: true
                font.family: Tokens.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: Tokens.text
                text: root.winTitle
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        visible: root.winTitle !== "" && root.player !== null
        Layout.fillWidth: true
        implicitHeight: 1
        color: Tokens.tokenColor("textMuted", 0.35)
    }

    // Reproductor.
    ColumnLayout {
        visible: root.player !== null
        Layout.fillWidth: true
        spacing: 8
        Caption { text: root.player?.identity ?? "" }
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Image {
                visible: (root.player?.trackArtUrl ?? "") !== ""
                source: root.player?.trackArtUrl ?? ""
                Layout.preferredWidth: 64
                Layout.preferredHeight: 64
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(128, 128)
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    font.family: Tokens.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Bold
                    color: Tokens.text
                    text: root.player?.trackTitle || "Sin título"
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    font.family: Tokens.fontFamily
                    font.pixelSize: 13
                    color: Tokens.textMuted
                    text: root.player?.trackArtist ?? ""
                    elide: Text.ElideRight
                }
                Row {
                    Layout.topMargin: 4
                    spacing: 16
                    Repeater {
                        model: [
                            { icon: "\u{F04AE}", ok: root.player?.canGoPrevious, run: () => root.player.previous() },
                            { icon: Media.playing ? "\u{F03E4}" : "\u{F040A}", ok: root.player?.canTogglePlaying, run: () => root.player.togglePlaying() },
                            { icon: "\u{F04AD}", ok: root.player?.canGoNext, run: () => root.player.next() }
                        ]
                        Text {
                            required property var modelData
                            font.family: Tokens.iconFont
                            font.pixelSize: 22
                            opacity: modelData.ok ? 1 : 0.35
                            color: ch.hovered ? Tokens.accent : Tokens.text
                            text: modelData.icon
                            HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                            TapHandler { enabled: parent.modelData.ok === true; onTapped: parent.modelData.run() }
                        }
                    }
                }
            }
        }
        Fader {
            visible: (root.player?.positionSupported ?? false) && (root.player?.length ?? 0) > 0
            Layout.fillWidth: true
            value: root.player ? root.player.position / Math.max(1, root.player.length) : 0
            onMoved: v => { if (root.player?.canSeek) root.player.position = v * root.player.length }
        }
    }
}
