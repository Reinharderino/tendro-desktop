// Launcher dentro del notch (idea de Ambxst; diseño en el canvas "Shell Tendro:
// notch y launcher" de Claude Design). Reemplaza a anyrun cuando la barra es la
// de Quickshell. Modos, también por prefijo en la búsqueda:
//   Apps          .desktop (DesktopEntries); empieza-con antes que contiene
//   Portapapeles  "v texto" o SUPER+SHIFT+V · ↵ pega en la ventana (Ctrl+V, o
//                 Ctrl+Shift+V si es una terminal), ⇧↵ sólo copia, ⇧Supr borra.
//                 Las imágenes se previsualizan debajo de la lista.
//   Emoji         ":nieve" · emoji.json (Unicode 18 + nombres CLDR en español);
//                 se copia y se escribe en la ventana que tenía el foco
//   Calcular      "=2*(3+4)" · sólo números y + - * / % ( ) . ^ — nada más se evalúa
//   Ventanas      ventanas abiertas de Hyprland → foco
// Teclas: ↑↓ elegir, ↵ abrir, Tab modo siguiente, Esc cerrar.
// ponytail: sin frecencia ni fuzzy real; si el orden molesta, sumar un conteo de usos.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Hyprland

ColumnLayout {
    id: root
    spacing: 12
    implicitWidth: 560

    readonly property var modes: [
        { id: "apps",  name: "Apps",          icon: "\u{F003B}" },
        { id: "clip",  name: "Portapapeles",  icon: "\u{F0192}" },
        { id: "emoji", name: "Emoji",         icon: "\u{F0785}" },
        { id: "calc",  name: "Calcular",      icon: "\u{F00EC}" },
        { id: "win",   name: "Ventanas",      icon: "\u{F05AF}" }
    ]
    property string mode: Hub.launcherMode
    property int sel: 0
    readonly property string query: input.text.trim()

    // El prefijo manda sobre el chip elegido.
    readonly property string effMode: query.startsWith("!") ? "run"
                                    : query.startsWith("=") ? "calc"
                                    : query.startsWith(":") ? "emoji"
                                    : query.startsWith("v ") ? "clip" : mode
    readonly property string needle: query.replace(/^[=:]|^v /, "").toLowerCase()

    function close() { Hub.launcher = false }

    // ── Comando (!): el texto tal cual, sin pasar a minúsculas ──────────────
    // ↵ en segundo plano (avisa sólo si falla); Shift+↵ en una terminal que
    // queda abierta para ver la salida. El comando va como $1, nunca interpolado.
    readonly property string runCmd: query.startsWith("!") ? query.slice(1).trim() : ""
    readonly property string runQuiet:
        'sh -c "$1" >/dev/null 2>&1 || { c=$?; notify-send -a Lanzador -u low "El comando falló (código $c)" ' +
        '"$(printf %s "$1" | sed -e "s/&/\\&amp;/g" -e "s/</\\&lt;/g" -e "s/>/\\&gt;/g")"; }'

    // ── Portapapeles: se pide la lista al abrir el modo ─────────────────────
    property var clipLines: []
    Process {
        id: clipList
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clipLines = text.split("\n").filter(l => l !== "")
        }
    }
    onEffModeChanged: { sel = 0; if (effMode === "clip") clipList.running = true }
    Component.onCompleted: if (effMode === "clip") clipList.running = true
    // Las vistas previas son capturas de varios MB en tmpfs: se borran al cerrar.
    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", previewDir])

    // Ventana que tenía el foco al abrir: decide la tecla de pegar. Las terminales
    // pegan con Ctrl+Shift+V; Ctrl+V ahí mete un ^V literal.
    readonly property string targetApp: (Hyprland.activeToplevel?.wayland?.appId ?? "").toLowerCase()
    readonly property bool targetIsTerm: /kitty|alacritty|konsole|foot|ghostty|wezterm|terminal/.test(targetApp)
    readonly property string pasteKeys: targetIsTerm ? "wtype -M ctrl -M shift v -m shift -m ctrl" : "wtype -M ctrl v -m ctrl"

    // Todos los comandos llevan el id como argumento ($1) y validado numérico:
    // el texto del portapapeles nunca pasa por el shell.
    function clipCopy(id, paste) {
        if (!/^\d+$/.test(id)) return;
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy' + (paste ? "; sleep 0.25; " + pasteKeys : ""), "sh", id]);
    }
    Process { id: clipDel; onExited: clipList.running = true }
    function clipDelete(r) {
        if (!r || !/^\d+$/.test(r.clipId)) return;
        clipDel.command = ["sh", "-c", 'cliphist list | awk -F "\t" -v id="$1" \'$1 == id\' | cliphist delete', "sh", r.clipId];
        clipDel.running = true;
    }

    // Vista previa de imagen: se decodifica sólo la elegida, a un archivo en
    // $XDG_RUNTIME_DIR (tmpfs, del usuario, se borra al apagar).
    readonly property var selResult: results[sel] ?? null
    readonly property string previewDir: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-clip"
    property string previewPath: ""
    Process { id: clipPreview; onExited: code => { if (code === 0) root.previewPath = "file://" + command[6] } }
    onSelResultChanged: {
        previewPath = "";
        if (effMode !== "clip" || !selResult?.image || !/^\d+$/.test(selResult.clipId)) return;
        clipPreview.command = ["sh", "-c", 'mkdir -p "$1" && { [ -s "$3" ] || cliphist decode "$2" > "$3"; }', "sh",
                               previewDir, selResult.clipId, previewDir + "/" + selResult.clipId];
        clipPreview.running = true;
    }

    // ── Emoji: [emoji, nombre es, palabras clave es, nombre en, grupo] ───────
    // Generado por tools/emoji-gen.py (instrucciones arriba del script); se
    // regenera al salir una versión nueva de Unicode.
    property var emojis: []
    FileView {
        path: Quickshell.shellDir + "/emoji.json"
        onLoaded: { try { root.emojis = JSON.parse(text()); } catch (e) { console.warn("emoji.json ilegible:", e); } }
    }

    // ── Calculadora: whitelist estricta antes de evaluar ────────────────────
    function calc(expr) {
        const e = expr.replace(/\^/g, "**").replace(/,/g, ".");
        if (e === "" || !/^[0-9+\-*/%().\s*]+$/.test(e)) return null;
        try {
            const v = Function('"use strict"; return (' + e + ')')();
            return typeof v === "number" && isFinite(v) ? Math.round(v * 1e10) / 1e10 : null;
        } catch (err) { return null; }
    }

    readonly property var results: {
        const n = needle;
        if (effMode === "apps") {
            const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay);
            const hit = a => (a.name + " " + (a.genericName ?? "") + " " + (a.keywords ?? []).join(" ")).toLowerCase();
            const starts = n ? apps.filter(a => a.name.toLowerCase().startsWith(n)) : apps.slice().sort((a, b) => a.name.localeCompare(b.name));
            const rest = n ? apps.filter(a => !a.name.toLowerCase().startsWith(n) && hit(a).includes(n)) : [];
            return starts.concat(rest).slice(0, 8).map(a => ({
                name: a.name, sub: a.genericName || a.comment || "", iconPath: Quickshell.iconPath(a.icon, "application-x-executable"),
                run: () => a.execute()
            }));
        }
        if (effMode === "clip") {
            return clipLines.filter(l => !n || l.toLowerCase().includes(n)).slice(0, 8).map(l => {
                const tab = l.indexOf("\t"), id = l.slice(0, tab), text = l.slice(tab + 1);
                const binary = text.startsWith("[[ binary");
                const image = binary && /\b(png|jpe?g|webp|gif|bmp)\b/.test(text);
                return { name: image ? "Imagen" : text, sub: image ? text.replace(/^\[\[ binary data |\]\]$/g, "") : "#" + id,
                         glyph: image ? "\u{F02E9}" : binary ? "\u{F0214}" : "\u{F0192}",
                         clipId: id, image: image,
                         hint: root.targetIsTerm ? "↵ pegar en terminal" : "↵ pegar",
                         run: () => root.clipCopy(id, true), copy: () => root.clipCopy(id, false) };
            });
        }
        if (effMode === "emoji") {
            // Nombre que empieza con la búsqueda primero, después palabras clave.
            const name = e => e[1].toLowerCase(), all = e => (e[1] + " " + e[2] + " " + e[3]).toLowerCase();
            const list = !n ? emojis.slice(0, 8)
                : emojis.filter(e => name(e).startsWith(n)).concat(emojis.filter(e => !name(e).startsWith(n) && all(e).includes(n)));
            return list.slice(0, 8).map(e => ({
                name: e[1], sub: e[4] + (e[2] ? " · " + e[2] : ""), emoji: e[0], hint: "↵ pegar",
                // Se copia y, cuando el foco vuelve a la ventana anterior, se pega con
                // Ctrl+V: `wtype <emoji>` no llega a apps Electron/Chromium (usa un
                // keymap temporal que ignoran). El emoji va como argumento ($1).
                run: () => Quickshell.execDetached(["sh", "-c", 'wl-copy -- "$1"; sleep 0.25; ' + root.pasteKeys, "sh", e[0]])
            }));
        }
        if (effMode === "run") {
            const cmd = runCmd;
            return !cmd ? [] : [{ name: cmd, sub: "Shift+↵ en una terminal", glyph: "\u{F018D}", hint: "↵ ejecutar",
                                  run: () => Quickshell.execDetached(["sh", "-c", runQuiet, "sh", cmd]),
                                  copy: () => Quickshell.execDetached(["alacritty", "--hold", "-e", "sh", "-c", cmd]) }];
        }
        if (effMode === "calc") {
            const v = calc(needle);
            return v === null ? [] : [{ name: "= " + v, sub: needle, glyph: "\u{F00EC}", hint: "↵ copiar",
                                        run: () => Quickshell.execDetached(["wl-copy", String(v)]) }];
        }
        // Ventanas
        return Hyprland.toplevels.values
            .filter(t => !n || ((t.title ?? "") + " " + (t.wayland?.appId ?? "")).toLowerCase().includes(n))
            .slice(0, 8).map(t => ({
                name: t.title || "(sin título)", sub: (t.wayland?.appId ?? "") + " · workspace " + (t.workspace?.name ?? "?"),
                iconPath: Quickshell.iconPath(DesktopEntries.heuristicLookup(t.wayland?.appId ?? "")?.icon ?? t.wayland?.appId ?? "", "application-x-executable"),
                run: () => t.wayland?.activate()
            }));
    }

    function activate(i, copyOnly) {
        const r = results[i];
        if (!r) return;
        (copyOnly && r.copy ? r.copy : r.run)();
        close();
    }

    // ── Búsqueda ────────────────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 46
        radius: Tokens.innerRadius
        color: "transparent"
        border.width: Tokens.shape.border
        border.color: Tokens.tokenColor(Tokens.shape.borderColor)
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12; anchors.rightMargin: 12
            spacing: 10
            Text { font.family: Tokens.iconFont; font.pixelSize: 20; color: Tokens.accent; text: "\u{F0349}" } // magnify
            TextInput {
                id: input
                Layout.fillWidth: true
                focus: true
                font.family: Tokens.fontFamily
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: Tokens.text
                selectionColor: Tokens.accent
                selectedTextColor: Tokens.surface
                clip: true
                Component.onCompleted: forceActiveFocus()
                Text {
                    visible: input.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    font: input.font
                    color: Tokens.textMuted
                    text: "Buscar apps, = calcular, : emoji, v portapapeles, ! comando"
                }
                onTextChanged: root.sel = 0
                Keys.onPressed: ev => {
                    if (ev.key === Qt.Key_Escape) { root.close(); ev.accepted = true }
                    else if (ev.key === Qt.Key_Down) { root.sel = Math.min(root.sel + 1, root.results.length - 1); ev.accepted = true }
                    else if (ev.key === Qt.Key_Up) { root.sel = Math.max(root.sel - 1, 0); ev.accepted = true }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { root.activate(root.sel, ev.modifiers & Qt.ShiftModifier); ev.accepted = true }
                    else if (ev.key === Qt.Key_Delete && (ev.modifiers & Qt.ShiftModifier) && root.effMode === "clip") { root.clipDelete(root.selResult); ev.accepted = true }
                    else if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) {
                        const i = root.modes.findIndex(m => m.id === root.mode);
                        const d = ev.key === Qt.Key_Backtab ? -1 : 1;
                        root.mode = root.modes[(i + d + root.modes.length) % root.modes.length].id;
                        input.text = "";
                        ev.accepted = true;
                    }
                }
            }
            Caption { text: root.modes.find(m => m.id === root.effMode)?.name ?? ""; font.letterSpacing: 1 }
        }
    }

    // ── Modos ───────────────────────────────────────────────────────────────
    Row {
        spacing: 6
        Repeater {
            model: root.modes
            Rectangle {
                required property var modelData
                readonly property bool on: modelData.id === root.effMode
                width: chipRow.implicitWidth + 20
                height: 28
                radius: Tokens.innerRadius
                color: on ? Tokens.accent : (chipHover.hovered ? Tokens.tokenColor("textMuted", 0.14) : "transparent")
                border.width: on ? 0 : 1
                border.color: Tokens.tokenColor("textMuted", 0.45)
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text { anchors.verticalCenter: parent.verticalCenter; font.family: Tokens.iconFont; font.pixelSize: 14; color: parent.parent.on ? Tokens.surface : Tokens.text; text: parent.parent.modelData.icon }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: Tokens.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                        font.capitalization: Font.AllUppercase; font.letterSpacing: 1
                        color: parent.parent.on ? Tokens.surface : Tokens.text
                        text: parent.parent.modelData.name
                    }
                }
                HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { root.mode = parent.modelData.id; input.text = ""; input.forceActiveFocus() } }
            }
        }
    }

    // ── Resultados ──────────────────────────────────────────────────────────
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Repeater {
            model: root.results
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool on: index === root.sel
                Layout.fillWidth: true
                implicitHeight: 50
                radius: Tokens.innerRadius
                color: on ? Tokens.accent : (rowHover.hovered ? Tokens.tokenColor("textMuted", 0.14) : "transparent")
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: 10
                    spacing: 12
                    Item {
                        implicitWidth: 28; implicitHeight: 28
                        IconImage { visible: !!row.modelData.iconPath; anchors.fill: parent; source: row.modelData.iconPath ?? "" }
                        Text {
                            visible: !!row.modelData.emoji
                            anchors.centerIn: parent
                            font.pixelSize: 24
                            text: row.modelData.emoji ?? ""
                        }
                        Text {
                            visible: !row.modelData.iconPath && !row.modelData.emoji
                            anchors.centerIn: parent
                            font.family: Tokens.iconFont; font.pixelSize: 22
                            color: row.on ? Tokens.surface : Tokens.text
                            text: row.modelData.glyph ?? ""
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            font.family: Tokens.fontFamily; font.pixelSize: 16; font.weight: Font.Bold
                            color: row.on ? Tokens.surface : Tokens.text
                            text: row.modelData.name
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            font.family: Tokens.fontFamily; font.pixelSize: 13
                            color: row.on ? Tokens.surface : Tokens.text
                            opacity: 0.75
                            text: row.modelData.sub ?? ""
                            elide: Text.ElideRight
                        }
                    }
                    // El atajo sólo en la fila elegida: repetido en todas es ruido.
                    Caption { visible: !!row.modelData.hint && row.on; color: Tokens.surface; text: row.modelData.hint ?? "" }
                }
                HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) root.sel = row.index }
                TapHandler { onTapped: root.activate(row.index) }
            }
        }
        Text {
            visible: root.results.length === 0
            Layout.fillWidth: true
            topPadding: 12; bottomPadding: 12; leftPadding: 12
            font.family: Tokens.fontFamily; font.pixelSize: 14
            color: Tokens.textMuted
            text: root.effMode === "calc" ? "Escribí una cuenta: =2*(3+4)"
                    : root.effMode === "run" ? "Escribí un comando: !systemctl --user restart quickshell" : "Sin resultados" + (root.needle ? " para «" + root.needle + "»" : "")
        }
    }

    // ── Vista previa de imagen del portapapeles ─────────────────────────────
    Rectangle {
        visible: root.effMode === "clip" && root.previewPath !== ""
        Layout.fillWidth: true
        implicitHeight: 200
        radius: Tokens.innerRadius
        color: Tokens.tokenColor("text", 0.05)
        clip: true
        Image {
            anchors.fill: parent
            anchors.margins: 6
            source: root.previewPath
            sourceSize.width: 1060   // vista previa: no decodificar una captura de 5360 px entera
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
        }
    }

    // ── Atajos ──────────────────────────────────────────────────────────────
    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Tokens.tokenColor("textMuted", 0.35) }
    Row {
        spacing: 18
        Repeater {
            model: root.effMode === "clip" ? ["↵ pegar", "⇧↵ copiar", "⇧Supr borrar", "Esc cerrar"]
                                           : ["↵ abrir", "↑↓ elegir", "Tab modo", "Esc cerrar"]
            Caption { required property string modelData; text: modelData; font.letterSpacing: 1 }
        }
    }
}
