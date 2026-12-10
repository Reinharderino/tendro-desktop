// Página de Bluetooth del dashboard (reemplaza a blueman-manager). Se abre con
// la flecha del toggle de Bluetooth; ‹ vuelve. Hub.dashPage === "bt".
//   · Mis dispositivos: interruptor para conectar, batería si la informa, y
//     olvidar (al pasar el mouse; pide un segundo clic para confirmar).
//   · Disponibles: busca SOLO mientras la página está abierta (discovering
//     gasta radio y batería de los periféricos). Clic = emparejar, confiar y
//     conectar.
// El agente de emparejamiento (PIN / confirmar clave) sigue siendo el de
// blueman-applet: Quickshell no registra uno propio.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

ColumnLayout {
    id: page
    spacing: 12
    property bool nested: false

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled === true
    readonly property var paired: Bluetooth.devices.values.filter(d => d.paired || d.bonded)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    // Sin nombre propio BlueZ pone la MAC con guiones: no sirve para elegir.
    readonly property var nearby: Bluetooth.devices.values
        .filter(d => !d.paired && !d.bonded && d.deviceName !== "" && d.name !== d.address.replace(/:/g, "-"))
        .sort((a, b) => a.name.localeCompare(b.name))

    // Buscar mientras la página exista y el adaptador esté prendido.
    function setDiscovery(want) { if (adapter && adapter.enabled && adapter.discovering !== want) adapter.discovering = want }
    Component.onCompleted: setDiscovery(true)
    Component.onDestruction: setDiscovery(false)
    onOnChanged: setDiscovery(on)

    function glyph(icon) {
        return icon.startsWith("audio-headset") ? "\u{F02CE}"
             : icon.startsWith("audio") ? "\u{F02CB}"
             : icon === "input-gaming" ? "\u{F0297}"
             : icon === "input-keyboard" ? "\u{F030C}"
             : icon === "input-mouse" ? "\u{F037D}"
             : icon === "phone" ? "\u{F011C}"
             : "\u{F00AF}";
    }
    function busy(d) { return d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting || d.pairing }
    function status(d) {
        return d.pairing ? "Emparejando…"
             : d.state === BluetoothDeviceState.Connecting ? "Conectando…"
             : d.state === BluetoothDeviceState.Disconnecting ? "Desconectando…"
             : d.connected ? "Conectado"
             : (d.paired || d.bonded) ? "Desconectado" : "Disponible";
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
            text: "Bluetooth"
        }
        PillSwitch {
            checked: page.on
            enabled: page.adapter !== null
            onToggled: page.adapter.enabled = !page.adapter.enabled
        }
    }

    Caption {
        visible: !page.on
        Layout.fillWidth: true
        text: page.adapter === null ? "No se encontró un adaptador Bluetooth" : "Bluetooth apagado"
    }

    // ── Mis dispositivos ───────────────────────────────────────────────────
    Card {
        visible: page.on && page.paired.length > 0
        flat: page.nested
        Layout.fillWidth: true
        padding: 8
        implicitHeight: mine.implicitHeight + padding * 2
        ColumnLayout {
            id: mine
            anchors { left: parent.left; right: parent.right }
            spacing: 2
            Caption { Layout.leftMargin: 6; Layout.topMargin: 4; Layout.bottomMargin: 2; text: "Mis dispositivos" }
            Repeater {
                model: page.paired
                DeviceRow {
                    required property var modelData
                    device: modelData
                    Layout.fillWidth: true
                }
            }
        }
    }

    // ── Disponibles ────────────────────────────────────────────────────────
    Card {
        visible: page.on
        flat: page.nested
        Layout.fillWidth: true
        padding: 8
        implicitHeight: avail.implicitHeight + padding * 2
        ColumnLayout {
            id: avail
            anchors { left: parent.left; right: parent.right }
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6; Layout.topMargin: 4; Layout.bottomMargin: 2
                Caption { Layout.fillWidth: true; text: "Disponibles" }
                Spinner { visible: page.adapter?.discovering ?? false; size: 14 }
                Caption { visible: page.adapter?.discovering ?? false; text: "buscando"; rightPadding: 6 }
            }
            Caption {
                visible: page.nearby.length === 0
                Layout.leftMargin: 6; Layout.bottomMargin: 6
                text: "Pon el dispositivo en modo emparejamiento"
                opacity: 0.8
            }
            Repeater {
                model: page.nearby
                DeviceRow {
                    required property var modelData
                    device: modelData
                    Layout.fillWidth: true
                }
            }
        }
    }

    // ── Fila de dispositivo ─────────────────────────────────────────────────
    component DeviceRow: Rectangle {
        id: row
        property var device
        readonly property bool known: device.paired || device.bonded
        readonly property bool working: page.busy(device)
        property bool armForget: false
        implicitHeight: 54
        radius: Tokens.innerRadius
        color: rowHover.hovered ? Tokens.tokenColor("text", 0.06) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }

        // Recién emparejado desde "Disponibles": confiar (reconexión sola) y conectar.
        Connections {
            target: row.device
            function onPairedChanged() { if (row.device.paired && !row.device.connected) { row.device.trusted = true; row.device.connect() } }
        }
        Timer { id: disarm; interval: 3000; onTriggered: row.armForget = false }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6; anchors.rightMargin: 6
            spacing: 12

            // Ícono en círculo: acento cuando está conectado.
            Rectangle {
                implicitWidth: 38; implicitHeight: 38; radius: 19
                color: row.device.connected ? Tokens.accent : Tokens.tokenColor("text", 0.08)
                Behavior on color { ColorAnimation { duration: 160 } }
                Text {
                    anchors.centerIn: parent
                    font.family: Tokens.iconFont; font.pixelSize: 20
                    color: row.device.connected ? Tokens.surface : Tokens.text
                    text: page.glyph(row.device.icon)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                    color: Tokens.text
                    text: row.device.name
                    elide: Text.ElideRight
                }
                RowLayout {
                    spacing: 6
                    Text {
                        font.family: Tokens.fontFamily; font.pixelSize: 12
                        color: row.working ? Tokens.accent : Tokens.textMuted
                        text: page.status(row.device)
                    }
                    // Batería: barrita + porcentaje.
                    Rectangle {
                        visible: row.device.connected && row.device.batteryAvailable
                        implicitWidth: 26; implicitHeight: 6; radius: 3
                        color: Tokens.tokenColor("textMuted", 0.3)
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, row.device.battery))
                            height: parent.height; radius: parent.radius
                            color: row.device.battery < 0.2 ? Tokens.accent2 : Tokens.accent
                        }
                    }
                    Text {
                        visible: row.device.connected && row.device.batteryAvailable
                        font.family: Tokens.fontFamily; font.pixelSize: 12
                        color: Tokens.textMuted
                        text: Math.round(row.device.battery * 100) + "%"
                    }
                }
            }

            // Olvidar: sólo emparejados, al pasar el mouse. Primer clic arma.
            Rectangle {
                visible: row.known && (rowHover.hovered || row.armForget) && !row.working
                implicitWidth: row.armForget ? forgetLabel.implicitWidth + 16 : 30
                implicitHeight: 30; radius: 15
                color: row.armForget ? Tokens.accent2 : (forgetHover.hovered ? Tokens.tokenColor("text", 0.10) : "transparent")
                Text {
                    id: forgetLabel
                    anchors.centerIn: parent
                    font.family: row.armForget ? Tokens.fontFamily : Tokens.iconFont
                    font.pixelSize: row.armForget ? 12 : 17
                    font.weight: Font.DemiBold
                    color: row.armForget ? Tokens.surface : Tokens.textMuted
                    text: row.armForget ? "¿Olvidar?" : "\u{F09E7}"   // delete_outline
                }
                HoverHandler { id: forgetHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        if (row.armForget) { row.armForget = false; row.device.forget(); }
                        else { row.armForget = true; disarm.restart(); }
                    }
                }
            }

            Spinner { visible: row.working; size: 18 }
            PillSwitch {
                visible: row.known && !row.working
                checked: row.device.connected
                onToggled: row.device.connected ? row.device.disconnect() : row.device.connect()
            }
            Text {
                visible: !row.known && !row.working
                font.family: Tokens.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase; font.letterSpacing: 1
                color: pairHover.hovered ? Tokens.accent2 : Tokens.accent
                text: "Emparejar"
                HoverHandler { id: pairHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: row.device.pair() }
            }
        }
        HoverHandler { id: rowHover }
    }

    // ── Piezas chicas ───────────────────────────────────────────────────────
    component PillSwitch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()
        implicitWidth: 40; implicitHeight: 22; radius: 11
        opacity: enabled ? 1 : 0.4
        color: checked ? Tokens.accent : Tokens.tokenColor("textMuted", 0.35)
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle {
            width: 16; height: 16; radius: 8
            y: 3; x: sw.checked ? sw.width - width - 3 : 3
            color: sw.checked ? Tokens.surface : Tokens.text
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: sw.enabled; onTapped: sw.toggled() }
    }

    component Spinner: Text {
        property int size: 16
        font.family: Tokens.iconFont; font.pixelSize: size
        color: Tokens.accent
        text: "\u{F0772}"   // loading
        RotationAnimation on rotation { running: visible; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
    }
}
