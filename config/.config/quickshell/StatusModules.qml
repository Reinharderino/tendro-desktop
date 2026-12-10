// Módulos de estado de la isla derecha, en el orden de modules-right de waybar:
// cafeína, audio, bluetooth, red, perfil de energía, cpu, memoria, temperatura,
// Caps/Num, clima, luz nocturna, tema. (Reloj, privacidad, bandeja y apagado
// siguen en Bar.qml.) Lo que en waybar era sólo texto (cpu/mem/temp: sus glifos
// están vacíos en config.jsonc) acá también es sólo texto.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.UPower

Row {
    id: mods
    height: parent ? parent.height : 28

    // Corre un comando y entrega su stdout recortado cada `every` ms (0 = una vez).
    // ponytail: polling con fork; para cpu/mem/temp/leds cada pocos segundos alcanza.
    component Poll: Item {
        id: poll
        property var command: []
        property int every: 5000
        property string out: ""
        function refresh() { if (!proc.running) proc.running = true }
        Process {
            id: proc
            command: poll.command
            stdout: StdioCollector { onStreamFinished: poll.out = text.trim() }
        }
        Timer { interval: Math.max(1, poll.every); running: true; repeat: poll.every > 0; triggeredOnStart: true; onTriggered: poll.refresh() }
    }

    // ── Grabación (record.sh): sólo mientras graba; clic = detener ──
    BarButton {
        visible: Session.recording
        icon: "\u{F044A}"   // md-record_rec
        label: Session.recordElapsed
        fg: "#e65a64"
        tooltip: "Grabando · clic para detener (o CTRL+SHIFT+Print)"
        onClicked: Session.toggleRecording()
        SequentialAnimation on opacity {
            running: Session.recording; loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        }
    }

    // ── Cafeína (idle_inhibitor): glifo Nerd; en waybar el icono estaba vacío ──
    BarButton {
        icon: Session.caffeine ? "\u{F0176}" : "\u{F0FAB}" // md-coffee / md-coffee_off_outline
        fg: Session.caffeine ? Tokens.accent : Tokens.textMuted
        tooltip: Session.caffeine ? "Cafeína: hypridle en pausa" : "Cafeína: apagada"
        onClicked: Session.caffeine = !Session.caffeine
    }

    AudioModule {}

    // ── Bluetooth: alias y batería del conectado ──
    // Clic = página de Bluetooth del dashboard (BluetoothPage); derecho = prender/apagar.
    BarButton {
        readonly property var adapter: Bluetooth.defaultAdapter
        readonly property var conn: Bluetooth.devices.values.filter(d => d.connected)
        visible: adapter !== null
        icon: !adapter?.enabled ? "\u{F00B2}" : conn.length ? "\u{F00B1}" : "\u{F00AF}"
        label: conn.length ? conn[0].name + (conn[0].batteryAvailable ? " " + Math.round(conn[0].battery * 100) + "%" : "") : ""
        tooltip: (conn.length ? conn.map(d => d.name).join("\n") : (adapter?.enabled ? "Bluetooth: sin conexiones" : "Bluetooth apagado"))
                 + "\nClic: dispositivos · Derecho: " + (adapter?.enabled ? "apagar" : "prender")
        onClicked: { Hub.dashboard = true; Hub.dashPage = "bt" }
        onRightClicked: adapter.enabled = !adapter.enabled
    }

    // ── Red: IP/CIDR de la interfaz de la ruta por defecto (format-ethernet) ──
    BarButton {
        Poll {
            id: net
            every: 10000
            // "ip/cidr dev gw" de la interfaz que sale a internet; vacío = sin red.
            command: ["sh", "-c", "set -- $(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* via \\([^ ]*\\) dev \\([^ ]*\\).*/\\1 \\2/p'); [ -n \"$2\" ] && echo \"$(ip -o -4 addr show dev $2 | awk '{print $4}' | head -1) $2 $1\""]
        }
        readonly property var parts: net.out.split(" ")
        readonly property bool online: net.out !== ""
        fg: online ? Tokens.text : Tokens.accent2
        label: online ? parts[0] : "Desconectado \u26A0"
        tooltip: online ? parts[1] + " vía " + parts[2] : "Sin ruta por defecto"
    }

    // ── Perfil de energía: clic rota balanced → performance → power-saver ──
    BarButton {
        readonly property int prof: PowerProfiles.profile
        icon: prof === PowerProfile.Performance ? "\u{F04C5}" : prof === PowerProfile.PowerSaver ? "\u{F032A}" : "\u{F05D1}" // md-speedometer / md-leaf / md-scale_balance
        fg: prof === PowerProfile.Performance ? Tokens.accent : Tokens.text
        tooltip: "Perfil de energía: " + PowerProfile.toString(prof)
        onClicked: PowerProfiles.profile = prof === PowerProfile.Balanced ? PowerProfile.Performance
                                     : prof === PowerProfile.Performance ? PowerProfile.PowerSaver : PowerProfile.Balanced
    }

    // ── CPU: % desde /proc/stat entre dos lecturas ──
    BarButton {
        property var last: null
        property int usage: 0
        Poll {
            every: 5000
            command: ["sh", "-c", "head -1 /proc/stat"]
            onOutChanged: {
                const v = out.split(/\s+/).slice(1).map(Number);
                const idle = v[3] + (v[4] || 0), total = v.reduce((a, b) => a + b, 0);
                if (parent.last) {
                    const dt = total - parent.last.total, di = idle - parent.last.idle;
                    if (dt > 0) parent.usage = Math.round(100 * (1 - di / dt));
                }
                parent.last = { total, idle };
            }
        }
        label: usage + "%"
        tooltip: "CPU"
    }

    // ── Memoria: (MemTotal - MemAvailable) / MemTotal ──
    BarButton {
        Poll { id: mem; every: 10000; command: ["sh", "-c", "awk '/MemTotal|MemAvailable/{print $2}' /proc/meminfo"] }
        readonly property var kb: mem.out.split("\n").map(Number)
        label: kb.length === 2 && kb[0] > 0 ? Math.round(100 * (1 - kb[1] / kb[0])) + "%" : ""
        tooltip: kb.length === 2 ? "RAM: " + ((kb[0] - kb[1]) / 1048576).toFixed(1) + " / " + (kb[0] / 1048576).toFixed(1) + " GiB" : ""
    }

    // ── Temperatura CPU (coretemp Package, la misma ruta que waybar); ≥ 80 °C = baliza ──
    BarButton {
        Poll { id: temp; every: 5000; command: ["sh", "-c", "cat /sys/devices/platform/coretemp.0/hwmon/hwmon*/temp1_input"] }
        readonly property int c: Math.round(Number(temp.out) / 1000)
        fg: c >= 80 ? Tokens.accent2 : Tokens.text
        label: temp.out !== "" ? c + "°C" : ""
        tooltip: "CPU (coretemp)"
    }

    // ── Caps / Num: LEDs de sysfs (cualquier teclado encendido = activo) ──
    Item {
        width: kbdRow.implicitWidth + 12
        height: parent.height
        Poll {
            id: leds
            every: 1000
            command: ["sh", "-c", "c=0; n=0; for f in /sys/class/leds/*::capslock/brightness; do [ \"$(cat $f)\" != 0 ] && c=1; done; for f in /sys/class/leds/*::numlock/brightness; do [ \"$(cat $f)\" != 0 ] && n=1; done; echo $c$n"]
        }
        Row {
            id: kbdRow
            anchors.centerIn: parent
            spacing: 10
            Repeater {
                model: [{ name: "Caps", on: leds.out[0] === "1" }, { name: "Num", on: leds.out[1] === "1" }]
                Text {
                    required property var modelData
                    font.family: Tokens.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: modelData.on ? Tokens.accent : Tokens.textMuted
                    text: modelData.name
                }
            }
        }
    }

    // ── Clima: el mismo weather.py de waybar (JSON text/tooltip), cada 30 min ──
    BarButton {
        Poll { id: weather; every: 1800000; command: ["sh", "-c", WaybarCfg.expand(WaybarCfg.cfg["custom/weather"]?.exec ?? "")] }
        readonly property var w: { try { return JSON.parse(weather.out) } catch (e) { return ({}) } }
        visible: (w.text ?? "") !== ""
        label: w.text ?? ""
        // El tooltip de weather.py trae markup Pango (<span>, <b>): se deja el texto.
        tooltip: (w.tooltip ?? "").replace(/<[^>]+>/g, "")
        onClicked: Quickshell.execDetached(["qs", "ipc", "call", "dashboard", "weather"])
    }

    // ── Luz nocturna: sunset-toggle.sh status/toggle (JSON text/class/tooltip) ──
    BarButton {
        id: sunset
        Poll { id: sun; every: 30000; command: ["sh", "-c", WaybarCfg.expand(WaybarCfg.cfg["custom/sunset"]?.exec ?? "")] }
        readonly property var s: { try { return JSON.parse(sun.out) } catch (e) { return ({}) } }
        icon: s.text ?? ""
        fg: s.class === "on" ? Tokens.accent : Tokens.text
        tooltip: s.tooltip ?? ""
        Timer { id: sunRefresh; interval: 400; onTriggered: sun.refresh() }
        onClicked: { Quickshell.execDetached(["sh", "-c", WaybarCfg.expand(WaybarCfg.cfg["custom/sunset"]?.["on-click"] ?? "")]); sunRefresh.restart() }
    }

    // ── Tema: menú de theme_menu.xml con los menu-actions de waybar (theme.sh) ──
    BarButton {
        id: themeBtn
        icon: WaybarCfg.cfg["custom/theme"]?.format ?? "\u{F03D8}"
        tooltip: WaybarCfg.cfg["custom/theme"]?.["tooltip-format"] ?? "Tema"
        onClicked: themeMenu.open()
        Menu { id: themeMenu; anchorItem: themeBtn; entries: WaybarCfg.menuFor(WaybarCfg.cfg["custom/theme"]) }
    }
}
