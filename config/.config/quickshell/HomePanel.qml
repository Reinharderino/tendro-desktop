// Panel Inicio: la carpeta personal ordenada de un vistazo. Reemplaza los
// accesos del escritorio (Hyprland no dibuja íconos) y separa los ocultos.
//   · SUPER+D o `qs ipc call home toggle`. Esc o clic afuera cierran.
//   · Secciones: Lugares, Recientes, Juegos (accesos de ~/Escritorio),
//     Por ordenar (archivos sueltos en ~) y Ocultos (lo que empieza con ".",
//     agrupado y cerrado por defecto).
//   · Escribir filtra todas las secciones; Enter abre el primer resultado.
// Datos: tools/home-scan.sh en cada apertura (shell, ~0,1 s). Abrir = xdg-open
// (carpetas: Yazi en Alacritty, ver ~/.local/share/applications/yazi-alacritty.desktop);
// juegos = gio launch. Mover usa `mv -n` (no pisa) y borrar va a la papelera
// (gio trash): ambas piden un segundo clic para confirmar.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: root
    property bool shown: false
    property bool hiddenOpen: false
    property string query: ""
    readonly property string home: Quickshell.env("HOME")
    readonly property string needle: query.trim().toLowerCase()

    property var places: []
    property var games: []
    property var recents: []
    property var loose: []
    property var hidden: []

    IpcHandler {
        target: "home"
        function toggle(): void { root.shown = !root.shown }
        function close(): void { root.shown = false }
    }

    onShownChanged: { if (shown) { query = ""; scan.running = true } else hiddenOpen = false }

    Process {
        id: scan
        command: [root.home + "/.config/quickshell/tools/home-scan.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = [], g = [], r = [], l = [], h = [];
                for (const line of text.split("\n")) {
                    const f = line.split("\t");
                    if (f[0] === "place") p.push({ path: f[1], count: +f[2], name: f[1].split("/").pop() });
                    else if (f[0] === "game") g.push({ file: f[1], name: f[2], icon: f[3] ?? "" });
                    else if (f[0] === "recent") r.push({ path: f[1], when: f[2], name: f[1].split("/").pop() });
                    else if (f[0] === "loose") l.push({ path: f[1], name: f[1].split("/").pop() });
                    else if (f[0] === "hidden") h.push(f[1]);
                }
                root.places = p; root.games = g; root.recents = r; root.loose = l; root.hidden = h;
            }
        }
    }

    // ── Reglas ──────────────────────────────────────────────────────────────
    function match(name) { return !needle || name.toLowerCase().includes(needle) }

    function placeGlyph(name) {
        return ({ "Documentos": "\u{F0219}", "Descargas": "\u{F01DA}", "Imágenes": "\u{F02E9}",
                  "Música": "\u{F075A}", "Vídeos": "\u{F0381}", "Proyectos": "\u{F0169}",
                  "dev": "\u{F018D}", "Games": "\u{F0297}" })[name] ?? "\u{F024B}";
    }

    // Destino sugerido para un archivo suelto: { label, dir } o { label, trash }.
    // ponytail: por extensión; una regla nueva es una línea más.
    function suggest(name) {
        const ext = name.includes(".") ? name.split(".").pop().toLowerCase() : "";
        const dl = home + "/Descargas", docs = home + "/Documentos", pics = home + "/Imágenes";
        if (["log", "out", "tmp"].includes(ext)) return { label: "Papelera", trash: true };
        if (["zip", "7z", "rar", "tgz", "gz", "xz", "zst", "iso"].includes(ext)) return { label: "Descargas", dir: dl };
        if (["pdf", "doc", "docx", "odt", "txt", "xlsx", "ods", "sfdisk"].includes(ext)) return { label: "Documentos", dir: docs };
        if (["png", "jpg", "jpeg", "gif", "webp", "svg"].includes(ext)) return { label: "Imágenes", dir: pics };
        return null;
    }

    // Ocultos en grupos. El orden importa: los temporales ganan a todo.
    readonly property var hiddenGroups: [
        { id: "temp",   name: "Temporales y respaldos", glyph: "\u{F00E2}",
          test: n => /\.(tmp|bak|swp|backup)$|\.bak-|\.tmp\.|-swp$|history-\d+|^\.[^.]*\.kate-swp$/.test(n) },
        { id: "config", name: "Configuración del sistema", glyph: "\u{F0493}",
          test: n => /^\.(config|local|gnupg|ssh|pki|keychain|gitconfig|gitignore|bash\w*|profile|dmrc|gtkrc-2\.0|icons|dotfiles.*|nv|nvidia-settings-rc|xinitrc|zsh\w*|cache|bitwarden-ssh-agent\.sock)$/.test(n) },
        { id: "dev",    name: "Desarrollo e IA", glyph: "\u{F1064}",
          test: n => /^\.(cargo|npm|bun|rustup|go|dotnet|nuget|java|android|docker|omnisharp|gradle|m2|vscode\w*|minio|ops|pi|opencode|aider.*|codex|gemini|copilot|continue|claude.*|claudito|impeccable|ollama|ServiceHub)$/.test(n) },
        { id: "apps",   name: "Apps y juegos", glyph: "\u{F08C6}",
          test: n => /^\.(mozilla|librewolf|firedragon|steam\w*|kodi|mame|mixxx|dosbox|thunderbird|wine\w*|var|vst\w*)$/.test(n) },
        { id: "other",  name: "Otros", glyph: "\u{F01D8}", test: n => true }
    ]
    function groupOf(n) { return hiddenGroups.find(g => g.test(n)).id }

    // ── Acciones ────────────────────────────────────────────────────────────
    function open(path) { Quickshell.execDetached(["xdg-open", path]); shown = false }
    function launch(file) { Quickshell.execDetached(["gio", "launch", file]); shown = false }
    Process {
        id: act
        stderr: StdioCollector { id: actErr }
        onExited: code => {
            if (code !== 0) Quickshell.execDetached(["notify-send", "-a", "Inicio", "No se pudo completar", actErr.text.trim() || command.join(" ")]);
            scan.running = true;
        }
    }
    function moveTo(path, dir) { act.command = ["mv", "-n", "--", path, dir + "/"]; act.running = true }
    function trash(paths) { act.command = ["gio", "trash", "--", ...paths]; act.running = true }

    function firstResult() {
        const g = games.find(x => match(x.name)); if (g) return () => launch(g.file);
        const p = places.find(x => match(x.name)); if (p) return () => open(p.path);
        const r = recents.find(x => match(x.name)); if (r) return () => open(r.path);
        const l = loose.find(x => match(x.name)); if (l) return () => open(l.path);
        return null;
    }

    // ── Ventana ─────────────────────────────────────────────────────────────
    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-home"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: Tokens.tokenColor("bg", 0.55)
                TapHandler { onTapped: root.shown = false }
            }

            Card {
                anchors.centerIn: parent
                width: Math.min(parent.width - 120, 1100)
                height: Math.min(parent.height - 140, 780)
                padding: 18
                stripeColor: "transparent"
                TapHandler {}   // el clic dentro no cierra

                // Buscador: siempre con el foco; escribir filtra.
                Rectangle {
                    id: search
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: 44
                    radius: Tokens.innerRadius
                    color: "transparent"
                    border.width: Math.max(1, Tokens.shape.border)
                    border.color: Tokens.tokenColor(Tokens.shape.borderColor)
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        spacing: 10
                        Text { font.family: Tokens.iconFont; font.pixelSize: 20; color: Tokens.accent; text: "\u{F10B5}" } // folder_home
                        TextInput {
                            id: input
                            Layout.fillWidth: true
                            focus: true
                            font.family: Tokens.fontFamily; font.pixelSize: 17; font.weight: Font.DemiBold
                            color: Tokens.text
                            selectionColor: Tokens.accent
                            selectedTextColor: Tokens.surface
                            clip: true
                            onTextChanged: root.query = text
                            Component.onCompleted: forceActiveFocus()
                            Keys.onEscapePressed: root.query !== "" ? text = "" : root.shown = false
                            Keys.onReturnPressed: { const f = root.firstResult(); if (f) f() }
                            Keys.onEnterPressed: { const f = root.firstResult(); if (f) f() }
                            Text {
                                visible: input.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                font: input.font
                                color: Tokens.textMuted
                                text: "Buscar en tu carpeta personal"
                            }
                        }
                        Caption { text: "Esc cerrar" }
                    }
                }

                Flickable {
                    id: flick
                    anchors { left: parent.left; right: parent.right; top: search.bottom; bottom: parent.bottom; topMargin: 14 }
                    contentHeight: body.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: body
                        width: flick.width
                        spacing: 14

                        // ── Lugares + Recientes ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            visible: placesRep.count + recentRep.count > 0

                            Section {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 3
                                Layout.alignment: Qt.AlignTop
                                title: "Lugares"
                                visible: root.places.some(p => root.match(p.name))
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: 8; rowSpacing: 8
                                    Repeater {
                                        id: placesRep
                                        model: root.places.filter(p => root.match(p.name))
                                        Row_ {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            filled: true
                                            glyph: root.placeGlyph(modelData.name)
                                            label: modelData.name
                                            meta: String(modelData.count)
                                            onActivated: root.open(modelData.path)
                                        }
                                    }
                                }
                            }

                            Section {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 2
                                Layout.alignment: Qt.AlignTop
                                title: "Recientes"
                                visible: root.recents.some(r => root.match(r.name))
                                Repeater {
                                    id: recentRep
                                    model: root.recents.filter(r => root.match(r.name)).slice(0, 6)
                                    Row_ {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        glyph: /\.pdf$/i.test(modelData.name) ? "\u{F0226}" : /\.(png|jpe?g|gif|webp)$/i.test(modelData.name) ? "\u{F02E9}" : "\u{F0214}"
                                        label: modelData.name
                                        meta: root.ago(modelData.when)
                                        onActivated: root.open(modelData.path)
                                    }
                                }
                            }
                        }

                        // ── Juegos ──
                        Section {
                            Layout.fillWidth: true
                            title: "Juegos y accesos · " + root.games.length
                            visible: root.games.some(g => root.match(g.name))
                            GridLayout {
                                Layout.fillWidth: true
                                columns: Math.max(3, Math.floor(width / 128))
                                columnSpacing: 8; rowSpacing: 8
                                Repeater {
                                    model: root.games.filter(g => root.match(g.name))
                                    Rectangle {
                                        id: tile
                                        required property var modelData
                                        readonly property string iconSrc: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                        Layout.fillWidth: true
                                        implicitHeight: 104
                                        radius: Tokens.innerRadius
                                        color: tileHover.hovered ? Tokens.tokenColor("text", 0.10) : Tokens.tokenColor("text", 0.05)
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            width: parent.width - 16
                                            spacing: 8
                                            Item {
                                                Layout.alignment: Qt.AlignHCenter
                                                implicitWidth: 44; implicitHeight: 44
                                                IconImage {
                                                    anchors.fill: parent
                                                    visible: tile.iconSrc !== ""
                                                    source: tile.iconSrc
                                                }
                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: tile.iconSrc === ""
                                                    radius: 10
                                                    color: Tokens.tokenColor("accent", 0.18)
                                                    Text { anchors.centerIn: parent; font.family: Tokens.iconFont; font.pixelSize: 24; color: Tokens.accent; text: "\u{F0297}" }
                                                }
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                font.family: Tokens.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                                                color: Tokens.text
                                                text: tile.modelData.name
                                                elide: Text.ElideRight
                                                maximumLineCount: 2
                                                wrapMode: Text.Wrap
                                            }
                                        }
                                        HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: root.launch(tile.modelData.file) }
                                    }
                                }
                            }
                        }

                        // ── Por ordenar + Ocultos ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Section {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                title: "Por ordenar · " + root.loose.length + " sueltos en ~"
                                visible: root.loose.some(l => root.match(l.name))
                                Repeater {
                                    model: root.loose.filter(l => root.match(l.name))
                                    Row_ {
                                        id: lrow
                                        required property var modelData
                                        readonly property var sug: root.suggest(modelData.name)
                                        Layout.fillWidth: true
                                        glyph: sug?.trash ? "\u{F0A7A}" : sug ? "\u{F0252}" : "\u{F0214}"
                                        label: modelData.name
                                        // Mover si hay destino sugerido; papelera siempre.
                                        action: sug && !sug.trash ? "→ " + sug.label : ""
                                        trashable: true
                                        onActivated: root.open(modelData.path)
                                        onActionConfirmed: root.moveTo(modelData.path, sug.dir)
                                        onTrashConfirmed: root.trash([modelData.path])
                                    }
                                }
                            }

                            Section {
                                id: hid
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                readonly property var shownNames: root.hidden.filter(n => root.match(n))
                                // Con búsqueda se abre solo: buscar ".cargo" tiene que encontrarlo.
                                readonly property bool open: root.hiddenOpen || root.needle !== ""
                                title: "Ocultos · " + root.hidden.length
                                visible: shownNames.length > 0
                                headerAction: open ? "Ocultar" : "Mostrar"
                                onHeaderClicked: root.hiddenOpen = !root.hiddenOpen

                                Caption {
                                    visible: !hid.open
                                    Layout.fillWidth: true
                                    text: root.hiddenGroups.map(g => {
                                        const n = root.hidden.filter(x => root.groupOf(x) === g.id).length;
                                        return n ? g.name + " " + n : "";
                                    }).filter(s => s).join(" · ")
                                    wrapMode: Text.Wrap
                                }

                                Repeater {
                                    model: hid.open ? root.hiddenGroups : []
                                    ColumnLayout {
                                        id: grp
                                        required property var modelData
                                        readonly property var names: hid.shownNames.filter(n => root.groupOf(n) === modelData.id)
                                        visible: names.length > 0
                                        Layout.fillWidth: true
                                        spacing: 6
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8
                                            Text { font.family: Tokens.iconFont; font.pixelSize: 16; color: Tokens.textMuted; text: grp.modelData.glyph }
                                            Text {
                                                Layout.fillWidth: true
                                                font.family: Tokens.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                                                color: Tokens.text
                                                text: grp.modelData.name + " · " + grp.names.length
                                            }
                                            ArmButton {
                                                visible: grp.modelData.id === "temp"
                                                // Con búsqueda actúa sólo sobre lo filtrado: el texto lo dice.
                                                label: root.needle ? "Estos " + grp.names.length + " a la papelera" : "Todo a la papelera"
                                                onConfirmed: root.trash(grp.names.map(n => root.home + "/" + n))
                                            }
                                        }
                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Repeater {
                                                model: grp.names
                                                Rectangle {
                                                    required property string modelData
                                                    width: chipText.implicitWidth + 16; height: 24
                                                    radius: 12
                                                    color: chipHover.hovered ? Tokens.tokenColor("text", 0.12) : Tokens.tokenColor("text", 0.06)
                                                    Text {
                                                        id: chipText
                                                        anchors.centerIn: parent
                                                        font.family: Tokens.fontFamily; font.pixelSize: 12
                                                        color: Tokens.text
                                                        text: parent.modelData
                                                    }
                                                    HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                                                    TapHandler { onTapped: root.open(root.home + "/" + parent.modelData) }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Caption {
                            visible: root.needle !== "" && !root.anyMatch
                            Layout.alignment: Qt.AlignHCenter
                            text: "Nada coincide con «" + root.query + "»"
                        }
                    }
                }
            }
        }
    }

    readonly property bool anyMatch: places.some(x => match(x.name)) || games.some(x => match(x.name))
        || recents.some(x => match(x.name)) || loose.some(x => match(x.name)) || hidden.some(n => match(n))

    function ago(iso) {
        const d = (Date.now() - Date.parse(iso)) / 86400000;
        return d < 1 ? "hoy" : d < 2 ? "ayer" : d < 7 ? Math.floor(d) + " días" : new Date(iso).toLocaleDateString(Qt.locale("es_CL"), "d MMM");
    }

    // ── Piezas ──────────────────────────────────────────────────────────────
    // Sección: tarjeta plana con título y acción opcional en el encabezado.
    component Section: Rectangle {
        id: sec
        property string title
        property string headerAction: ""
        signal headerClicked()
        default property alias content: col.data
        implicitHeight: col.implicitHeight + 24
        radius: Tokens.innerRadius + 4
        color: Tokens.tokenColor("text", 0.035)
        ColumnLayout {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Caption { Layout.fillWidth: true; text: sec.title }
                Text {
                    visible: sec.headerAction !== ""
                    font.family: Tokens.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase; font.letterSpacing: 1.5
                    color: shHover.hovered ? Tokens.accent2 : Tokens.accent
                    text: sec.headerAction
                    HoverHandler { id: shHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: sec.headerClicked() }
                }
            }
        }
    }

    // Fila: glifo, nombre, dato a la derecha y acción con confirmación opcional.
    component Row_: Rectangle {
        id: r
        property string glyph
        property string label
        property string meta: ""
        property string action: ""
        property bool filled: false
        property bool trashable: false
        signal activated()
        signal actionConfirmed()
        signal trashConfirmed()
        implicitHeight: 38
        radius: Tokens.innerRadius
        color: rHover.hovered ? Tokens.tokenColor("text", 0.09) : filled ? Tokens.tokenColor("text", 0.05) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10; anchors.rightMargin: 8
            spacing: 10
            Text { font.family: Tokens.iconFont; font.pixelSize: 18; color: Tokens.textMuted; text: r.glyph }
            Text {
                Layout.fillWidth: true
                font.family: Tokens.fontFamily; font.pixelSize: 13
                color: Tokens.text
                text: r.label
                elide: Text.ElideMiddle
            }
            Caption { visible: r.meta !== ""; text: r.meta }
            ArmButton { id: arm; visible: r.action !== ""; label: r.action; onConfirmed: r.actionConfirmed() }
            ArmButton { id: bin; visible: r.trashable; label: "Papelera"; onConfirmed: r.trashConfirmed() }
        }
        HoverHandler { id: rHover; cursorShape: Qt.PointingHandCursor }
        // El clic sobre los botones no abre el archivo.
        TapHandler {
            onTapped: ev => {
                const first = arm.visible ? arm : bin.visible ? bin : null;
                if (!first || ev.position.x < first.mapToItem(r, 0, 0).x - 4) r.activated();
            }
        }
    }

    // Botón de dos clics: el primero arma ("¿Seguro?"), el segundo confirma.
    component ArmButton: Rectangle {
        id: ab
        property string label
        property bool armed: false
        signal confirmed()
        implicitWidth: abText.implicitWidth + 16
        implicitHeight: 24
        radius: 12
        color: armed ? Tokens.accent2 : abHover.hovered ? Tokens.tokenColor("accent", 0.22) : Tokens.tokenColor("accent", 0.12)
        Text {
            id: abText
            anchors.centerIn: parent
            font.family: Tokens.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
            color: ab.armed ? Tokens.surface : Tokens.accent
            text: ab.armed ? "¿Seguro?" : ab.label
        }
        Timer { id: abDisarm; interval: 3000; onTriggered: ab.armed = false }
        HoverHandler { id: abHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
            onTapped: {
                if (ab.armed) { ab.armed = false; ab.confirmed() }
                else { ab.armed = true; abDisarm.restart() }
            }
        }
    }
}
