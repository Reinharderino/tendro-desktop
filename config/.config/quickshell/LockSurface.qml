// Contenido de la pantalla de bloqueo (una por monitor, la monta Lock.qml).
// Mismo lenguaje que el resto del shell: wallpaper del monitor desenfocado, velo
// del bg del tema para el contraste, y el campo dentro de una Card (forma y
// vidrio de Tokens.shape, así sigue a classic/soft y a los 7 temas).
// No sabe de PAM ni de WlSessionLock: recibe estado y emite submit(). Eso deja
// probarla en una ventana común sin bloquear la sesión.
// Abajo: el reproductor (Media.qml; los controles andan bloqueado, como en un
// teléfono) y cuántas notificaciones llegaron. De esas, SÓLO el número y la app:
// el contenido no se muestra con la sesión bloqueada.
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell

Item {
    id: root
    property string wallpaper: ""   // ruta absoluta; vacío o no-imagen = fondo plano
    property bool busy: false       // PAM verificando
    property bool failed: false     // último intento rechazado
    property var newApps: []        // appName de cada notificación llegada bloqueado
    readonly property var player: Media.player
    signal submit(string password)

    onFailedChanged: if (failed) input.clear()

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle { anchors.fill: parent; color: Tokens.bg }
    Image {
        id: wp
        anchors.fill: parent
        source: root.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // ponytail: el blur no necesita la foto a resolución nativa
        sourceSize.width: 1280
        visible: false
    }
    MultiEffect {
        anchors.fill: wp
        source: wp
        visible: wp.status === Image.Ready
        blurEnabled: true
        blur: 1
        blurMax: 64
    }
    // Velo: el texto va sobre una foto cualquiera, el contraste no se negocia.
    Rectangle { anchors.fill: parent; color: Tokens.tokenColor("bg", 0.78) }

    Column {
        anchors.centerIn: parent
        spacing: 8

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.family: Tokens.fontFamily
            font.pixelSize: 150
            font.weight: Font.Medium
            color: Tokens.text
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: clock.date.toLocaleDateString(Qt.locale(), "dddd d 'de' MMMM")
            font.family: Tokens.fontFamily
            font.pixelSize: 24
            color: Tokens.textMuted
        }
        Item { width: 1; height: 36 }

        Card {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340; height: 58
            opacity: root.busy ? 0.6 : 1

            TextInput {
                id: input
                anchors.fill: parent
                focus: true
                Component.onCompleted: forceActiveFocus()
                enabled: !root.busy
                echoMode: TextInput.Password
                passwordCharacter: "●"
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                font.pixelSize: 16
                font.letterSpacing: 4
                color: Tokens.text
                selectionColor: Tokens.accent2
                onAccepted: if (text !== "") root.submit(text)
            }
            Text {
                anchors.centerIn: parent
                visible: input.text === ""
                text: root.busy ? "Verificando…" : "Contraseña"
                font.family: Tokens.fontFamily
                font.pixelSize: 16
                font.italic: true
                color: Tokens.textMuted
            }
        }
        // El acento (naranjo en goretex) sólo aparece acá: contraseña incorrecta.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: root.failed ? 1 : 0
            text: "Incorrecta"
            font.family: Tokens.fontFamily
            font.pixelSize: 15
            font.weight: Font.DemiBold
            color: Tokens.accent
        }
    }

    Column {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 48 }
        spacing: 14

        // Reproductor: carátula, título, artista y anterior/play/siguiente.
        Card {
            visible: root.player !== null
            anchors.horizontalCenter: parent.horizontalCenter
            width: 380; height: 92
            padding: 12
            stripeColor: "transparent"
            RowLayout {
                anchors.fill: parent
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 68; Layout.preferredHeight: 68
                    radius: Tokens.innerRadius
                    color: Tokens.tokenColor("text", 0.06)
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(136, 136)
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: (root.player?.trackArtUrl ?? "") === ""
                        font.family: Tokens.iconFont
                        font.pixelSize: 28
                        color: Tokens.textMuted
                        text: "\u{F075A}"   // nf-md-music_note
                    }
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
                        text: root.player?.trackArtist || (root.player?.identity ?? "")
                        elide: Text.ElideRight
                    }
                    Row {
                        Layout.topMargin: 2
                        spacing: 18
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
                                color: mh.hovered ? Tokens.accent2 : Tokens.text
                                text: modelData.icon
                                HoverHandler { id: mh; cursorShape: Qt.PointingHandCursor }
                                TapHandler { enabled: parent.modelData.ok === true; onTapped: parent.modelData.run() }
                            }
                        }
                    }
                }
            }
        }

        // Notificaciones: "3 notificaciones · Discord, Signal". Nada del cuerpo.
        Text {
            visible: root.newApps.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: Tokens.fontFamily
            font.pixelSize: 15
            color: Tokens.textMuted
            text: {
                const n = root.newApps.length;
                const apps = [...new Set(root.newApps.filter(a => a))];
                const shown = apps.slice(0, 3).join(", ") + (apps.length > 3 ? " y " + (apps.length - 3) + " más" : "");
                return "\u{F009A}  " + n + (n === 1 ? " notificación" : " notificaciones") + (shown ? " · " + shown : "");
            }
        }
    }
}
