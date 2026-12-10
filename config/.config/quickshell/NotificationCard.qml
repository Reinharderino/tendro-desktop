// Una notificación como tarjeta del DS. La usan los popups y el historial del
// dashboard; `popup` decide si corre el temporizador.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

Card {
    id: card
    required property Notification n
    property bool popup: false
    property int count: 1   // agrupadas de la misma app (sólo popups)
    signal done()

    readonly property bool critical: n.urgency === NotificationUrgency.Critical
    // El acento2 (baliza) se reserva para lo urgente, como en swaync.
    stripeColor: critical ? Tokens.accent2 : Tokens.accent
    frameRole: popup ? "notification" : ""   // el historial (dentro del dashboard) va sin marco
    implicitHeight: col.implicitHeight + padding * 2

    // Pausa al pasar el mouse: si la estás leyendo, no se va.
    Timer {
        running: card.popup && Notifs.timeoutMs(card.n) > 0 && !hover.hovered
        interval: Notifs.timeoutMs(card.n)
        onTriggered: card.done()
    }
    // Si la app la cierra (o se descarta desde el historial), sale del popup.
    Connections { target: card.n; function onClosed() { Notifs.removePopup(card.n) } }

    HoverHandler { id: hover }
    // Click en el cuerpo = acción "default" si la app la ofrece; si no, descartar.
    TapHandler {
        onTapped: {
            const def = card.n.actions.find(a => a.identifier === "default");
            if (def) def.invoke(); else card.n.dismiss();
        }
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            // Sin barra lateral (capa suave), la urgencia la lleva un glifo de alerta.
            Text {
                visible: card.critical && Tokens.shape.stripe === 0
                font.family: Tokens.iconFont
                font.pixelSize: 15
                color: Tokens.accent2
                text: "\u{F0026}" // nf-md-alert
            }
            IconImage {
                visible: card.n.appIcon !== ""
                implicitSize: 16
                source: Quickshell.iconPath(card.n.appIcon, true)
            }
            Text {
                Layout.fillWidth: true
                font.family: Tokens.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1.5
                color: card.critical ? Tokens.accent2 : Tokens.textMuted
                text: (card.n.appName || "Aviso") + (card.count > 1 ? "  ·  " + card.count : "")
                elide: Text.ElideRight
            }
            Text {
                font.family: Tokens.iconFont
                font.pixelSize: 14
                color: closeHover.hovered ? Tokens.accent2 : Tokens.textMuted
                text: "\u{F0156}" // nf-md-close
                HoverHandler { id: closeHover }
                TapHandler { onTapped: card.n.dismiss() }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            // Imagen propia de la notificación (avatar, carátula). El icono de app va arriba.
            Image {
                visible: card.n.image !== ""
                source: card.n.image
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignTop
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(96, 96)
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
                    text: card.n.summary
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: card.n.body !== ""
                    font.family: Tokens.fontFamily
                    font.pixelSize: 14
                    color: Tokens.text
                    opacity: 0.85
                    text: card.n.body
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: card.popup ? 4 : 8
                    elide: Text.ElideRight
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
            }
        }

        // Hint `value` (0-100): barra, como la del OSD. Lo manda lpd8-launch.
        Rectangle {
            readonly property var value: card.n.hints["value"]
            visible: value !== undefined
            Layout.fillWidth: true
            implicitHeight: 6
            radius: Math.min(3, Tokens.innerRadius)
            color: Tokens.tokenColor("textMuted", 0.25)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(100, parent.value ?? 0)) / 100
                height: parent.height
                radius: parent.radius
                color: Tokens.accent
            }
        }

        RowLayout {
            readonly property var visibleActions: card.n.actions.filter(a => a.identifier !== "default")
            visible: visibleActions.length > 0
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: parent.visibleActions
                Rectangle {
                    required property NotificationAction modelData
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: Tokens.innerRadius
                    color: btnHover.hovered ? Tokens.accent : "transparent"
                    border.width: Math.max(1, Tokens.shape.border - 1)
                    border.color: Tokens.tokenColor(Tokens.shape.borderColor)
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Tokens.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.capitalization: Font.AllUppercase
                        color: btnHover.hovered ? Tokens.surface : Tokens.text
                        text: parent.modelData.text
                        elide: Text.ElideRight
                    }
                    HoverHandler { id: btnHover }
                    TapHandler { onTapped: parent.modelData.invoke() }
                }
            }
        }
    }
}
