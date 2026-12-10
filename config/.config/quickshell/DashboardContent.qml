// Contenido del dashboard (reloj y calendario, reproductor, audio, toggles,
// historial). Separado de su ventana para que lo usen dos hosts: el panel
// lateral (Dashboard.qml, con la barra waybar) y el notch (Notch.qml, con la
// barra de Quickshell). Ancho: el que le dé el host.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth

ColumnLayout {
    id: root
    spacing: 20
    // nested: dentro del notch las secciones son paneles planos (Card.flat),
    // no tarjetas sobre la tarjeta del notch.
    property bool nested: false

    // Estado de "luz nocturna": lo guarda sunset-toggle.sh en un archivo de
    // $XDG_RUNTIME_DIR (hyprsunset no expone estado). Se consulta al mostrarse.
    property bool night: false
    Process {
        id: nightCheck
        command: ["sh", "-c", "test -f \"$XDG_RUNTIME_DIR/hyprsunset-manual\""]
        onExited: code => root.night = code === 0
    }
    Component.onCompleted: nightCheck.running = true

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source] }
    readonly property var player: Media.player

    // ── Reloj + calendario ─────────────────────────────
    Card {
        flat: root.nested
        Layout.fillWidth: true
        implicitHeight: clock.implicitHeight + padding * 2
        SystemClock { id: sysclock; precision: SystemClock.Minutes }
        ColumnLayout {
            id: clock
            anchors { left: parent.left; right: parent.right }
            spacing: 4
            Text {
                font.family: Tokens.displayFont
                font.pixelSize: 56
                font.weight: Font.Bold
                color: Tokens.text
                text: Qt.formatTime(sysclock.date, "HH:mm")
            }
            Caption {
                text: sysclock.date.toLocaleDateString(Qt.locale("es_CL"), "dddd d 'de' MMMM")
            }
            // Calendario propio: MonthGrid de QtQuick.Controls no dibujaba
            // nada (sin error) y su estilo no sigue a los tokens.
            // 6 semanas x 7 días, lunes primero; los días de meses vecinos atenuados.
            Grid {
                id: cal
                Layout.fillWidth: true
                Layout.topMargin: 10
                columns: 7
                readonly property real cell: width / 7
                readonly property date first: new Date(sysclock.date.getFullYear(), sysclock.date.getMonth(), 1)
                // getDay(): 0 = domingo -> desplazamiento con lunes primero
                readonly property int lead: (first.getDay() + 6) % 7

                Repeater {
                    model: ["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"]
                    Text {
                        required property string modelData
                        width: cal.cell; height: 22
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Tokens.fontFamily
                        font.pixelSize: 12
                        font.capitalization: Font.AllUppercase
                        color: Tokens.textMuted
                        text: modelData
                    }
                }
                Repeater {
                    model: 42
                    Rectangle {
                        required property int index
                        readonly property date d: new Date(cal.first.getFullYear(), cal.first.getMonth(), index - cal.lead + 1)
                        readonly property bool inMonth: d.getMonth() === cal.first.getMonth()
                        readonly property bool today: inMonth && d.getDate() === sysclock.date.getDate()
                        width: cal.cell; height: 28
                        radius: Tokens.innerRadius
                        color: today ? Tokens.accent : "transparent"
                        Text {
                            anchors.centerIn: parent
                            font.family: Tokens.fontFamily
                            font.pixelSize: 14
                            font.weight: parent.today ? Font.Bold : Font.Normal
                            color: parent.today ? Tokens.surface : Tokens.text
                            opacity: parent.inMonth ? 1 : 0.3
                            text: parent.d.getDate()
                        }
                    }
                }
            }
        }
    }

    // ── Medios ─────────────────────────────────────────
    Card {
        flat: root.nested
        visible: root.player !== null
        Layout.fillWidth: true
        implicitHeight: media.implicitHeight + padding * 2

        ColumnLayout {
            id: media
            anchors { left: parent.left; right: parent.right }
            spacing: 10
            Caption { text: root.player?.identity ?? "" }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Image {
                    visible: (root.player?.trackArtUrl ?? "") !== ""
                    source: root.player?.trackArtUrl ?? ""
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 72
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(144, 144)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        font.family: Tokens.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.Bold
                        color: Tokens.text
                        text: root.player?.trackTitle || "Sin título"
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        font.family: Tokens.fontFamily
                        font.pixelSize: 14
                        color: Tokens.textMuted
                        text: root.player?.trackArtist ?? ""
                        elide: Text.ElideRight
                    }
                    Row {
                        spacing: 18
                        Layout.topMargin: 4
                        Repeater {
                            // nf-md: skip_previous, play/pause, skip_next
                            model: [
                                { icon: "\u{F04AE}", ok: root.player?.canGoPrevious, run: () => root.player.previous() },
                                { icon: root.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}", ok: root.player?.canTogglePlaying, run: () => root.player.togglePlaying() },
                                { icon: "\u{F04AD}", ok: root.player?.canGoNext, run: () => root.player.next() }
                            ]
                            Text {
                                required property var modelData
                                font.family: Tokens.iconFont
                                font.pixelSize: 24
                                opacity: modelData.ok ? 1 : 0.35
                                color: mh.hovered ? Tokens.accent : Tokens.text
                                text: modelData.icon
                                HoverHandler { id: mh }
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

    // ── Audio ──────────────────────────────────────────
    Card {
        flat: root.nested
        Layout.fillWidth: true
        implicitHeight: audio.implicitHeight + padding * 2
        ColumnLayout {
            id: audio
            anchors { left: parent.left; right: parent.right }
            spacing: 8
            // Enlace a la página del mezclador (volumen por aplicación).
            Text {
                Layout.alignment: Qt.AlignRight
                font.family: Tokens.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                color: mixLink.hovered ? Tokens.accent : Tokens.textMuted
                text: "Mezclador \u203A"
                HoverHandler { id: mixLink; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Hub.dashPage = "mixer" }
            }
            Repeater {
                model: [
                    { node: root.sink, label: "Salida", on: "\u{F057E}", off: "\u{F075F}" },
                    { node: root.source, label: "Micrófono", on: "\u{F036C}", off: "\u{F036D}" }
                ]
                ColumnLayout {
                    required property var modelData
                    readonly property PwNode node: modelData.node
                    readonly property bool muted: node?.audio?.muted ?? false
                    visible: node !== null
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Caption {
                            Layout.fillWidth: true
                            text: parent.parent.modelData.label + " · " + (parent.parent.node?.description || parent.parent.node?.nickname || "")
                            elide: Text.ElideRight
                        }
                        Text {
                            font.family: Tokens.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            color: parent.parent.muted ? Tokens.accent2 : Tokens.text
                            text: parent.parent.muted ? "MUTE" : Math.round((parent.parent.node?.audio?.volume ?? 0) * 100) + "%"
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            font.family: Tokens.iconFont
                            font.pixelSize: 20
                            color: parent.parent.muted ? Tokens.accent2 : Tokens.text
                            text: parent.parent.muted ? parent.parent.modelData.off : parent.parent.modelData.on
                            TapHandler { onTapped: { const a = parent.parent.parent.node.audio; a.muted = !a.muted } }
                        }
                        Fader {
                            Layout.fillWidth: true
                            value: parent.parent.node?.audio?.volume ?? 0
                            dimmed: parent.parent.muted
                            onMoved: v => parent.parent.node.audio.volume = v
                        }
                    }
                }
            }
        }
    }

    // ── Toggles ────────────────────────────────────────
    // Dentro de una Card: sueltos sobre el panel transparente, los
    // apagados (sólo borde) no se leen encima de una ventana oscura.
    Card {
        flat: root.nested
    Layout.fillWidth: true
    implicitHeight: toggles.implicitHeight + padding * 2
    GridLayout {
        id: toggles
        anchors { left: parent.left; right: parent.right }
        columns: 2
        columnSpacing: 10
        rowSpacing: 10
        Tile {
            Layout.fillWidth: true
            icon: Notifs.dnd ? "\u{F009B}" : "\u{F009A}" // bell_off / bell
            label: "No molestar"
            sub: Notifs.dnd ? "Sólo críticas" : Notifs.fullscreen ? "Auto: pantalla completa" : "Avisos activos"
            on: Notifs.dnd
            onClicked: Notifs.dnd = !Notifs.dnd
        }
        Tile {
            Layout.fillWidth: true
            icon: "\u{F0176}" // coffee
            label: "Cafeína"
            sub: Session.caffeine ? "Sin bloqueo" : "hypridle normal"
            on: Session.caffeine
            onClicked: Session.caffeine = !Session.caffeine
        }
        Tile {
            Layout.fillWidth: true
            icon: "\u{F0594}" // weather_night
            label: "Luz nocturna"
            sub: root.night ? "Forzada 3400K" : "Por horario"
            on: root.night
            onClicked: {
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/sunset-toggle.sh", "toggle"]);
                root.night = !root.night;
            }
        }
        Tile {
            Layout.fillWidth: true
            readonly property var adapter: Bluetooth.defaultAdapter
            readonly property var connectedDevs: Bluetooth.devices.values.filter(d => d.connected)
            available: adapter !== null
            icon: adapter?.enabled ? "\u{F00AF}" : "\u{F00B2}" // bluetooth / bluetooth_off
            label: "Bluetooth"
            sub: !adapter?.enabled ? "Apagado"
                : connectedDevs.length === 0 ? "Sin conexiones"
                : connectedDevs.map(d => d.name + (d.batteryAvailable ? " " + Math.round(d.battery * 100) + "%" : "")).join(", ")
            on: adapter?.enabled ?? false
            more: true
            onClicked: adapter.enabled = !adapter.enabled
            onMoreClicked: Hub.dashPage = "bt"
        }
        Tile {
            Layout.fillWidth: true
            Layout.columnSpan: 2
            icon: Networking.wifiEnabled ? "\u{F05A9}" : "\u{F05AA}" // wifi / wifi_off
            label: "Wi-Fi"
            // El escritorio vive por cable (eno1); el Wi-Fi queda de respaldo.
            // Por tipo, no por `networks` (el cable eno1 también la tiene).
            readonly property var wdev: Networking.devices.values.find(d => d.type === DeviceType.Wifi || typeof d.scannerEnabled === "boolean") ?? null
            readonly property var wnet: wdev ? wdev.networks.values.find(n => n.connected) ?? null : null
            sub: !Networking.wifiEnabled ? "Apagado"
                : wnet ? "Conectado a " + wnet.name
                : "Encendido (la conexión principal es por cable)"
            on: Networking.wifiEnabled
            more: true
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            onMoreClicked: Hub.dashPage = "wifi"   // WifiPage: redes, conectar, olvidar
        }
    }
    }

    // ── Historial de notificaciones ───────────────────
    // Encabezado en tarjeta por lo mismo que los toggles: legible
    // sobre cualquier ventana.
    Card {
        flat: root.nested
        Layout.fillWidth: true
        padding: 10
        implicitHeight: histHead.implicitHeight + padding * 2
        ColumnLayout {
            id: histHead
            anchors { left: parent.left; right: parent.right }
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Caption { Layout.fillWidth: true; text: "Notificaciones · " + Notifs.history.values.length }
                Text {
                    visible: Notifs.history.values.length > 0
                    font.family: Tokens.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 2
                    color: ch.hovered ? Tokens.accent2 : Tokens.accent
                    text: "Limpiar"
                    HoverHandler { id: ch }
                    TapHandler { onTapped: Notifs.clearAll() }
                }
            }
            Text {
                visible: Notifs.history.values.length === 0
                font.family: Tokens.fontFamily
                font.pixelSize: 14
                color: Tokens.text
                text: "Nada pendiente"
            }
        }
    }
    Repeater {
        // Las más nuevas primero.
        model: [...Notifs.history.values].reverse()
        NotificationCard {
            required property var modelData
            n: modelData
            flat: root.nested
            Layout.fillWidth: true
        }
    }
}
