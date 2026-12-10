// Página de Wi-Fi del dashboard (el "administrador", como la de Bluetooth). Se abre
// con la flecha del toggle de Wi-Fi; ‹ vuelve. Hub.dashPage === "wifi".
//   · Mis redes: las guardadas (known). Interruptor = conectar/desconectar; olvidar
//     al pasar el mouse (pide un segundo clic).
//   · Disponibles: escanea SÓLO mientras la página está abierta. Clic = despliega el
//     campo de contraseña (vacío para redes abiertas) y conecta con nmcli: la API de
//     Quickshell.Networking no recibe contraseñas para redes nuevas.
//   · Avanzado: nm-connection-editor (VPN, IP fija, etc.).
// Mismo patrón que BluetoothPage (componentes internos al final).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking

ColumnLayout {
    id: page
    spacing: 12
    property bool nested: false

    // El dispositivo Wi-Fi por su TIPO (DeviceType.Wifi). No por `networks`: el cable
    // (eno1) también la tiene y se colaba como si fuera Wi-Fi. Respaldo: scannerEnabled,
    // que sólo existe en WifiDevice.
    readonly property var dev: Networking.devices.values.find(d => d.type === DeviceType.Wifi || typeof d.scannerEnabled === "boolean") ?? null
    readonly property bool on: Networking.wifiEnabled
    // Un SSID puede verse desde varios puntos de acceso: se queda el más fuerte.
    readonly property var nets: {
        if (!dev) return [];
        const best = {};
        for (const n of dev.networks.values) {
            if (!n.name) continue;
            const prev = best[n.name];
            if (!prev || n.connected || (!prev.connected && page.sig(n) > page.sig(prev))) best[n.name] = n;
        }
        return Object.values(best).sort((a, b) => (b.connected - a.connected) || (page.sig(b) - page.sig(a)));
    }
    readonly property var mine: nets.filter(n => n.known)
    readonly property var avail: nets.filter(n => !n.known)

    property string pending: ""       // SSID al que se le está pidiendo contraseña
    property string message: ""       // resultado del último intento con nmcli

    function sig(n) { const s = n.signalStrength ?? 0; return s > 1 ? s / 100 : s }
    function glyph(n) {
        const s = sig(n);
        return s > 0.75 ? "\u{F0928}" : s > 0.5 ? "\u{F0925}" : s > 0.25 ? "\u{F0922}" : "\u{F091F}";
    }

    // Escanear mientras la página exista y el Wi-Fi esté prendido.
    function setScan(want) { if (dev && dev.scannerEnabled !== want) dev.scannerEnabled = want }
    Component.onCompleted: setScan(on)
    Component.onDestruction: setScan(false)
    onOnChanged: setScan(on)
    onDevChanged: setScan(on)

    // Conexión a red nueva: nmcli con argv (sin shell; la contraseña no pasa por sh).
    Process {
        id: nmConnect
        property string ssid: ""
        stderr: StdioCollector { id: nmErr }
        onExited: code => {
            page.message = code === 0 ? "Conectado a " + ssid
                         : "No se pudo conectar: " + (nmErr.text.trim().split("\n").pop() || ("código " + code));
            if (code === 0) page.pending = "";
        }
    }
    function connectNew(ssid, pw) {
        if (nmConnect.running) return;
        page.message = "Conectando a " + ssid + "…";
        nmConnect.ssid = ssid;
        nmConnect.command = ["nmcli", "device", "wifi", "connect", ssid].concat(pw !== "" ? ["password", pw] : []);
        nmConnect.running = true;
    }

    // ── Encabezado ──────────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            implicitWidth: 32; implicitHeight: 32; radius: Math.min(16, Tokens.innerRadius + 12)
            color: backHover.hovered ? Tokens.tokenColor("text", 0.10) : "transparent"
            Text { anchors.centerIn: parent; font.family: Tokens.iconFont; font.pixelSize: 22; color: Tokens.text; text: "\u{F0141}" }
            HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Hub.dashPage = "" }
        }
        Text {
            Layout.fillWidth: true
            font.family: Tokens.fontFamily; font.pixelSize: 20; font.weight: Font.Bold
            color: Tokens.text
            text: "Wi-Fi"
        }
        PillSwitch {
            checked: page.on
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        }
    }

    Caption {
        visible: !page.on || page.dev === null
        Layout.fillWidth: true
        text: page.dev === null ? "No se encontró un dispositivo Wi-Fi. Dispositivos de red: "
                                  + (Networking.devices.values.map(d => d.name).join(", ") || "ninguno")
            : Networking.wifiHardwareEnabled === false ? "Wi-Fi bloqueado por hardware"
            : "Wi-Fi apagado (la conexión principal es por cable)"
    }
    Caption {
        visible: page.message !== ""
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: page.message
    }

    // ── Mis redes ───────────────────────────────────────────────────────────
    Card {
        visible: page.on && page.mine.length > 0
        flat: page.nested
        Layout.fillWidth: true
        padding: 8
        implicitHeight: mineCol.implicitHeight + padding * 2
        ColumnLayout {
            id: mineCol
            anchors { left: parent.left; right: parent.right }
            spacing: 2
            Caption { Layout.leftMargin: 6; Layout.topMargin: 4; Layout.bottomMargin: 2; text: "Mis redes" }
            Repeater {
                model: page.mine
                NetRow { required property var modelData; net: modelData; Layout.fillWidth: true }
            }
        }
    }

    // ── Disponibles ─────────────────────────────────────────────────────────
    Card {
        visible: page.on && page.dev !== null
        flat: page.nested
        Layout.fillWidth: true
        padding: 8
        implicitHeight: availCol.implicitHeight + padding * 2
        ColumnLayout {
            id: availCol
            anchors { left: parent.left; right: parent.right }
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6; Layout.topMargin: 4; Layout.bottomMargin: 2
                Caption { Layout.fillWidth: true; text: "Disponibles" }
                Spinner { visible: page.dev?.scannerEnabled ?? false; size: 14 }
                Caption { visible: page.dev?.scannerEnabled ?? false; text: "buscando"; rightPadding: 6 }
            }
            Caption {
                visible: page.avail.length === 0
                Layout.leftMargin: 6; Layout.bottomMargin: 6
                text: "No hay otras redes a la vista"
                opacity: 0.8
            }
            Repeater {
                model: page.avail
                NetRow { required property var modelData; net: modelData; Layout.fillWidth: true }
            }
        }
    }

    // ── Avanzado ────────────────────────────────────────────────────────────
    Text {
        Layout.alignment: Qt.AlignRight
        font.family: Tokens.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase; font.letterSpacing: 1
        color: advHover.hovered ? Tokens.accent2 : Tokens.textMuted
        text: "Configuración avanzada \u{F0142}"
        HoverHandler { id: advHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached(["nm-connection-editor"]) }
    }

    // ── Fila de red ─────────────────────────────────────────────────────────
    component NetRow: Rectangle {
        id: row
        property var net
        readonly property bool known: net.known === true
        readonly property bool working: net.stateChanging === true
        readonly property bool asking: page.pending === net.name
        property bool armForget: false
        implicitHeight: 54 + (asking ? pwBox.height + 8 : 0)
        radius: Tokens.innerRadius
        color: rowHover.hovered || asking ? Tokens.tokenColor("text", 0.06) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on implicitHeight { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        clip: true
        Timer { id: disarm; interval: 3000; onTriggered: row.armForget = false }

        RowLayout {
            x: 6; width: parent.width - 12; height: 54
            spacing: 12

            Rectangle {
                implicitWidth: 38; implicitHeight: 38; radius: Math.min(19, Tokens.innerRadius + 15)
                color: row.net.connected ? Tokens.accent : Tokens.tokenColor("text", 0.08)
                Behavior on color { ColorAnimation { duration: 160 } }
                Text {
                    anchors.centerIn: parent
                    font.family: Tokens.iconFont; font.pixelSize: 20
                    color: row.net.connected ? Tokens.surface : Tokens.text
                    text: page.glyph(row.net)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold
                    color: Tokens.text
                    text: row.net.name
                    elide: Text.ElideRight
                }
                Text {
                    font.family: Tokens.dataFont; font.pixelSize: 12
                    color: row.working ? Tokens.accent : Tokens.textMuted
                    text: (row.working ? "Cambiando…" : row.net.connected ? "Conectada" : row.known ? "Guardada" : "Disponible")
                          + "  ·  " + Math.round(page.sig(row.net) * 100) + "%"
                }
            }

            // Olvidar: sólo guardadas, al pasar el mouse. Primer clic arma.
            Rectangle {
                visible: row.known && (rowHover.hovered || row.armForget) && !row.working
                implicitWidth: row.armForget ? forgetLabel.implicitWidth + 16 : 30
                implicitHeight: 30; radius: Math.min(15, Tokens.innerRadius + 12)
                color: row.armForget ? Tokens.accent2 : (forgetHover.hovered ? Tokens.tokenColor("text", 0.10) : "transparent")
                Text {
                    id: forgetLabel
                    anchors.centerIn: parent
                    font.family: row.armForget ? Tokens.fontFamily : Tokens.iconFont
                    font.pixelSize: row.armForget ? 12 : 17
                    font.weight: Font.DemiBold
                    color: row.armForget ? Tokens.surface : Tokens.textMuted
                    text: row.armForget ? "¿Olvidar?" : "\u{F09E7}"
                }
                HoverHandler { id: forgetHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        if (row.armForget) { row.armForget = false; row.net.forget(); }
                        else { row.armForget = true; disarm.restart(); }
                    }
                }
            }
            Spinner { visible: row.working; size: 18 }
            PillSwitch {
                visible: row.known && !row.working
                checked: row.net.connected
                onToggled: row.net.connected ? row.net.disconnect() : row.net.connect()
            }
            Text {
                visible: !row.known && !row.working
                font.family: Tokens.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase; font.letterSpacing: 1
                color: connHover.hovered ? Tokens.accent2 : Tokens.accent
                text: row.asking ? "Cancelar" : "Conectar"
                HoverHandler { id: connHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        page.message = "";
                        page.pending = row.asking ? "" : row.net.name;
                        if (page.pending !== "") pwInput.forceActiveFocus();
                    }
                }
            }
        }

        // Contraseña (redes nuevas). Enter = conectar; vacío = red abierta.
        Rectangle {
            id: pwBox
            visible: row.asking
            x: 56; y: 54; width: parent.width - 62; height: 34
            radius: Tokens.innerRadius
            color: Tokens.surface
            border.width: 1
            border.color: pwInput.activeFocus ? Tokens.accent : Tokens.tokenColor("textMuted", 0.4)
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 6
                spacing: 8
                Item {
                    Layout.fillWidth: true
                    implicitHeight: pwInput.implicitHeight
                    TextInput {
                        id: pwInput
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        font.family: Tokens.dataFont; font.pixelSize: 13
                        color: Tokens.text
                        echoMode: TextInput.Password
                        clip: true
                        onAccepted: page.connectNew(row.net.name, text)
                        Keys.onEscapePressed: page.pending = ""
                    }
                    Text {
                        visible: pwInput.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: Tokens.fontFamily; font.pixelSize: 12
                        color: Tokens.textMuted
                        text: "Contraseña (vacía si es abierta) · Enter"
                    }
                }
                Text {
                    font.family: Tokens.iconFont; font.pixelSize: 18
                    color: goHover.hovered ? Tokens.accent2 : Tokens.accent
                    text: nmConnect.running ? "\u{F0772}" : "\u{F0142}"
                    HoverHandler { id: goHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: page.connectNew(row.net.name, pwInput.text) }
                }
            }
        }
        HoverHandler { id: rowHover }
    }

    // ── Piezas chicas (las mismas de BluetoothPage) ─────────────────────────
    component PillSwitch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()
        implicitWidth: 40; implicitHeight: 22; radius: Math.min(11, Tokens.innerRadius + 8)
        opacity: enabled ? 1 : 0.4
        color: checked ? Tokens.accent : Tokens.tokenColor("textMuted", 0.35)
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle {
            width: 16; height: 16; radius: Math.min(8, Tokens.innerRadius + 5)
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
        text: "\u{F0772}"
        RotationAnimation on rotation { running: visible; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
    }
}
