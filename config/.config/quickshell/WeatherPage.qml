// Página "Tiempo" del dashboard (reemplaza al curl de wttr.in en una terminal).
// Se abre con clic en el clima de la barra o `qs ipc call dashboard weather`;
// ‹ vuelve. Hub.dashPage === "weather". Datos: wttr.in JSON j1, ubicación de
// ~/.config/weather-location (o por IP), pedidos al abrir la página (la barra sigue con su propio weather.py).
//   · Ahora: ícono grande, temperatura, descripción, sensación, humedad, viento.
//   · Próximas horas: cada 3 h, con probabilidad de lluvia.
//   · Días: hoy + 2, con máx/mín, salida y puesta del sol.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: page
    spacing: 12
    property bool nested: false

    property var d: null
    property string error: ""
    readonly property var cur: d?.current_condition?.[0] ?? null
    readonly property var days: d?.weather?.slice(0, 3) ?? []
    // Las próximas 6 franjas de 3 h a partir de la hora actual (hoy + mañana).
    readonly property var hours: {
        if (!d) return [];
        const now = new Date().getHours() * 100;
        const all = [];
        days.slice(0, 2).forEach((day, i) => day.hourly.forEach(h => all.push({ day: i, h })));
        return all.filter(x => x.day > 0 || +x.h.time + 300 > now).slice(0, 6);   // 6 caben en el ancho del dashboard
    }

    // Línea 2 del archivo: nombre a mostrar en vez del lugar más cercano de wttr.in.
    FileView { id: loc; path: Quickshell.env("HOME") + "/.config/weather-location" }
    readonly property string place: (loc.text().split("\n")[1] ?? "").trim() || (d?.nearest_area?.[0]?.areaName?.[0]?.value ?? "")

    Process {
        running: true
        // Ubicación igual que weather.py: ~/.config/weather-location o, sin él, por IP.
        command: ["sh", "-c", "curl -sf --max-time 10 -H 'Accept-Language: es' \"https://wttr.in/$(head -n1 ~/.config/weather-location 2>/dev/null)?format=j1&lang=es\""]
        stdout: StdioCollector {
            onStreamFinished: { try { page.d = JSON.parse(text); page.error = "" } catch (e) { page.error = "Respuesta inválida de wttr.in" } }
        }
        onExited: code => { if (code !== 0) page.error = "Sin conexión con wttr.in" }
    }

    // WWO weatherCode -> glifo Material (Nerd Font). night: luna en vez de sol.
    function icon(code, night) {
        const c = +code;
        if (c === 113) return night ? "\u{F0594}" : "\u{F0599}";                    // night / sunny
        if (c === 116) return night ? "\u{F0F31}" : "\u{F0595}";                    // partly_cloudy(_night)
        if (c === 119 || c === 122) return "\u{F0590}";                             // cloudy
        if ([143, 248, 260].includes(c)) return "\u{F0591}";                        // fog
        if ([200, 386, 389, 392, 395].includes(c)) return "\u{F067E}";              // lightning_rainy
        if ([227, 230].includes(c)) return "\u{F0F36}";                             // snowy_heavy
        if ([182, 185, 281, 284, 311, 314, 317, 320, 350, 362, 365, 374, 377].includes(c)) return "\u{F067F}"; // snowy_rainy
        if ([179, 323, 326, 329, 332, 335, 338, 368, 371].includes(c)) return "\u{F0598}"; // snowy
        if ([299, 302, 305, 308, 356, 359].includes(c)) return "\u{F0596}";         // pouring
        return "\u{F0597}";                                                         // rainy
    }
    function desc(x) { return x?.lang_es?.[0]?.value ?? x?.weatherDesc?.[0]?.value ?? "" }
    function hhmm(t) { return Math.floor(+t / 100) + "h" }
    // "07:12 AM" -> "07:12"
    function clock(s) {
        const m = /(\d+):(\d+)\s*(AM|PM)/.exec(s ?? "");
        if (!m) return s ?? "";
        const h = (+m[1] % 12) + (m[3] === "PM" ? 12 : 0);
        return String(h).padStart(2, "0") + ":" + m[2];
    }
    function dayName(date, i) {
        if (i === 0) return "Hoy";
        if (i === 1) return "Mañana";
        return ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"][new Date(date + "T12:00").getDay()];
    }

    component Stat: RowLayout {
        property string glyph
        property string value
        spacing: 4
        Text { font.family: Tokens.iconFont; font.pixelSize: 16; color: Tokens.textMuted; text: parent.glyph }
        Text { font.family: Tokens.fontFamily; font.pixelSize: 13; color: Tokens.text; text: parent.value }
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
            elide: Text.ElideRight
            font.family: Tokens.fontFamily; font.pixelSize: 20; font.weight: Font.Bold
            color: Tokens.text
            text: "Tiempo" + (page.place ? "  ·  " + page.place : "")
        }
    }

    Caption {
        visible: !page.d
        Layout.fillWidth: true
        text: page.error || "Consultando wttr.in…"
    }

    // ── Ahora ───────────────────────────────────────────────────────────────
    Card {
        visible: !!page.cur
        flat: page.nested
        Layout.fillWidth: true
        implicitHeight: now.implicitHeight + padding * 2
        RowLayout {
            id: now
            anchors { left: parent.left; right: parent.right }
            spacing: 14
            Text {
                font.family: Tokens.iconFont; font.pixelSize: 64
                color: Tokens.accent
                text: page.cur ? page.icon(page.cur.weatherCode, page.cur.isdaytime === "no") : ""
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    spacing: 10
                    Text {
                        font.family: Tokens.fontFamily; font.pixelSize: 40; font.weight: Font.Bold
                        color: Tokens.text
                        text: (page.cur?.temp_C ?? "") + "°"
                    }
                    ColumnLayout {
                        spacing: 0
                        Text { font.family: Tokens.fontFamily; font.pixelSize: 15; font.weight: Font.DemiBold; color: Tokens.text; text: page.desc(page.cur) }
                        Text { font.family: Tokens.fontFamily; font.pixelSize: 13; color: Tokens.textMuted; text: "Sensación " + (page.cur?.FeelsLikeC ?? "") + "°" }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 14
                    Stat { glyph: "\u{F058E}"; value: (page.cur?.humidity ?? "") + "%" }                                   // water_percent
                    Stat { glyph: "\u{F059D}"; value: (page.cur?.windspeedKmph ?? "") + " km/h " + (page.cur?.winddir16Point ?? "").replace(/W/g, "O") } // windy
                    Stat { glyph: "\u{F0A72}"; value: "UV " + (page.cur?.uvIndex ?? "") }                                  // sun_wireless
                }
            }
        }
    }

    // ── Próximas horas ──────────────────────────────────────────────────────
    Card {
        visible: page.hours.length > 0
        flat: page.nested
        Layout.fillWidth: true
        implicitHeight: hoursCol.implicitHeight + padding * 2
        ColumnLayout {
            id: hoursCol
            anchors { left: parent.left; right: parent.right }
            spacing: 8
            Caption { text: "Próximas horas" }
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: page.hours
                    ColumnLayout {
                        required property var modelData
                        readonly property int t: +modelData.h.time
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1   // columnas iguales
                        Layout.maximumWidth: 9999  // si no, el máximo es el ancho de sus textos
                        spacing: 4
                        Text { Layout.alignment: Qt.AlignHCenter; font.family: Tokens.fontFamily; font.pixelSize: 12; color: Tokens.textMuted; text: page.hhmm(parent.t) }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            font.family: Tokens.iconFont; font.pixelSize: 26; color: Tokens.text
                            text: page.icon(parent.modelData.h.weatherCode, parent.t < 600 || parent.t >= 2100)
                        }
                        Text { Layout.alignment: Qt.AlignHCenter; font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold; color: Tokens.text; text: parent.modelData.h.tempC + "°" }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            font.family: Tokens.fontFamily; font.pixelSize: 11
                            color: +parent.modelData.h.chanceofrain >= 40 ? Tokens.accent : Tokens.textMuted
                            text: "\u{F058C} " + parent.modelData.h.chanceofrain + "%"   // water
                        }
                    }
                }
            }
        }
    }

    // ── Días ────────────────────────────────────────────────────────────────
    Card {
        visible: page.days.length > 0
        flat: page.nested
        Layout.fillWidth: true
        implicitHeight: daysCol.implicitHeight + padding * 2
        ColumnLayout {
            id: daysCol
            anchors { left: parent.left; right: parent.right }
            spacing: 8
            Caption { text: "Pronóstico" }
            Repeater {
                model: page.days
                RowLayout {
                    required property var modelData
                    required property int index
                    readonly property var noon: modelData.hourly[4] ?? modelData.hourly[modelData.hourly.length - 1]
                    Layout.fillWidth: true
                    spacing: 10
                    Text { Layout.preferredWidth: 64; font.family: Tokens.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold; color: Tokens.text; text: page.dayName(parent.modelData.date, parent.index) }
                    Text { font.family: Tokens.iconFont; font.pixelSize: 22; color: Tokens.accent; text: page.icon(parent.noon.weatherCode, false) }
                    Text { Layout.fillWidth: true; elide: Text.ElideRight; font.family: Tokens.fontFamily; font.pixelSize: 13; color: Tokens.textMuted; text: page.desc(parent.noon) }
                    Stat { glyph: "\u{F059C}"; value: page.clock(parent.modelData.astronomy[0].sunrise) }   // sunset_up
                    Stat { glyph: "\u{F059B}"; value: page.clock(parent.modelData.astronomy[0].sunset) }    // sunset_down
                    Text {
                        Layout.preferredWidth: 72
                        horizontalAlignment: Text.AlignRight
                        font.family: Tokens.fontFamily; font.pixelSize: 14
                        color: Tokens.text
                        textFormat: Text.StyledText
                        text: "<b>" + parent.modelData.maxtempC + "°</b> <font color='" + Tokens.textMuted + "'>" + parent.modelData.mintempC + "°</font>"
                    }
                }
            }
        }
    }
}
