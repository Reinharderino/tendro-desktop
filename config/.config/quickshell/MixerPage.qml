// Página "Mezclador" del dashboard (reemplaza a pavucontrol para lo diario).
// Se abre con "Mezclador ›" en la tarjeta de audio, con clic en el volumen de la
// barra o con `qs ipc call dashboard mixer`; ‹ vuelve. Hub.dashPage === "mixer".
//   · Salida: los dispositivos de audio; clic = salida por defecto.
//   · Aplicaciones: un volumen y un mute por cada stream que está sonando.
// pavucontrol sigue en el clic del medio del volumen de la barra.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire

ColumnLayout {
    id: page
    spacing: 12
    property bool nested: false

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSink)
    // Tipo explícito: isSink da true también en streams de reproducción, y
    // properties["media.class"] sólo llega con el nodo ya rastreado.
    readonly property var apps: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream)
    // Sin tracker, PipeWire no manda volumen ni mute de esos nodos.
    PwObjectTracker { objects: page.sinks.concat(page.apps) }

    function appName(n) {
        const p = n.properties;
        return p["application.name"] || n.nickname || n.description || n.name || "Aplicación";
    }
    function appIcon(n) {
        const p = n.properties;
        return Quickshell.iconPath(p["application.icon-name"] || p["application.process.binary"] || "", "audio-x-generic");
    }

    // ── Encabezado ──────────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            implicitWidth: 32; implicitHeight: 32; radius: 16
            color: backHover.hovered ? Tokens.tokenColor("text", 0.10) : "transparent"
            Text { anchors.centerIn: parent; font.family: Tokens.iconFont; font.pixelSize: 22; color: Tokens.text; text: "\u{F0141}" }
            HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Hub.dashPage = "" }
        }
        Text {
            Layout.fillWidth: true
            font.family: Tokens.fontFamily; font.pixelSize: 20; font.weight: Font.Bold
            color: Tokens.text
            text: "Mezclador"
        }
    }

    // ── Salida ──────────────────────────────────────────────────────────────
    Card {
        flat: page.nested
        Layout.fillWidth: true
        implicitHeight: outs.implicitHeight + padding * 2
        ColumnLayout {
            id: outs
            anchors { left: parent.left; right: parent.right }
            spacing: 4
            Caption { text: "Salida" }
            Repeater {
                model: page.sinks
                Rectangle {
                    required property PwNode modelData
                    readonly property bool current: Pipewire.defaultAudioSink === modelData
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Tokens.innerRadius
                    color: current ? Tokens.tokenColor("accent", 0.18) : oh.hovered ? Tokens.tokenColor("text", 0.08) : "transparent"
                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        spacing: 10
                        Text {
                            font.family: Tokens.iconFont; font.pixelSize: 18
                            color: parent.parent.current ? Tokens.accent : Tokens.textMuted
                            text: parent.parent.current ? "\u{F0134}" : "\u{F0130}"   // md-check_circle / circle_outline
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: Tokens.fontFamily; font.pixelSize: 14
                            font.weight: parent.parent.current ? Font.DemiBold : Font.Normal
                            color: Tokens.text
                            text: parent.parent.modelData.description || parent.parent.modelData.nickname || parent.parent.modelData.name
                        }
                    }
                    HoverHandler { id: oh; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Pipewire.preferredDefaultAudioSink = parent.modelData }
                }
            }
        }
    }

    // ── Aplicaciones ────────────────────────────────────────────────────────
    Card {
        flat: page.nested
        Layout.fillWidth: true
        implicitHeight: appsCol.implicitHeight + padding * 2
        ColumnLayout {
            id: appsCol
            anchors { left: parent.left; right: parent.right }
            spacing: 10
            Caption { text: "Aplicaciones" }
            Caption {
                visible: page.apps.length === 0
                Layout.fillWidth: true
                text: "Ninguna aplicación está reproduciendo audio"
            }
            Repeater {
                model: page.apps
                ColumnLayout {
                    id: app
                    required property PwNode modelData
                    readonly property bool muted: modelData.audio?.muted ?? false
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        IconImage { implicitSize: 18; source: page.appIcon(app.modelData) }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                            color: Tokens.text
                            text: page.appName(app.modelData)
                                + (/^(audio stream|playback|output)\b/i.test(app.modelData.properties["media.name"] ?? "audio stream")
                                   ? "" : "  ·  " + app.modelData.properties["media.name"])   // sin nombres genéricos
                        }
                        Text {
                            font.family: Tokens.fontFamily; font.pixelSize: 13; font.weight: Font.Bold
                            color: app.muted ? Tokens.accent2 : Tokens.text
                            text: app.muted ? "MUTE" : Math.round((app.modelData.audio?.volume ?? 0) * 100) + "%"
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            font.family: Tokens.iconFont; font.pixelSize: 20
                            color: app.muted ? Tokens.accent2 : Tokens.text
                            text: app.muted ? "\u{F075F}" : "\u{F057E}"
                            TapHandler { onTapped: app.modelData.audio.muted = !app.muted }
                        }
                        Fader {
                            Layout.fillWidth: true
                            value: app.modelData.audio?.volume ?? 0
                            dimmed: app.muted
                            onMoved: v => app.modelData.audio.volume = v
                        }
                    }
                }
            }
        }
    }
}
