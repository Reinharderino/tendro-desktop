// Selector de wallpaper: overlay con una grilla de miniaturas de las carpetas de
// wallpaper.json (las mismas de la galería de hypr-ajustes). Elegir una la pone
// en todos los monitores vía scripts/wallpaper-set.sh, y con color dinámico el
// shell repinta solo.
//   · SUPER+SHIFT+B o `qs ipc call wallpaper toggle`. Esc o clic afuera cierran.
//   · Flechas o hjkl mueven, Enter aplica; también un clic.
//   · Subcarpetas: fila de chips arriba (sólo las que tienen imágenes, a
//     cualquier profundidad, sin ocultas). Tab / Shift+Tab cambian de carpeta.
//     Abre en la carpeta del wallpaper actual.
//   · Con color dinámico, arriba a la derecha va la paleta que saldría de la
//     imagen seleccionada (wallpaper-palette.py --preview; no escribe nada).
// ponytail: sólo imágenes fijas; gif/video siguen por la galería de hypr-ajustes
// (swww/mpvpaper). La lista de carpetas se rehace con `find` en cada apertura.
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool shown: false
    property var folders: []
    property string current: ""   // wallpaper del monitor enfocado
    property var dirs: []         // [{ path, name, count }], la raíz primero
    property string dir: ""       // carpeta mostrada
    property string only: ""      // si no está vacío, sólo se lista esa carpeta (capturas)

    function pickDir(i) {
        if (dirs.length) dir = dirs[(i + dirs.length) % dirs.length].path;
    }

    // Carpetas con imágenes bajo las raíces de wallpaper.json, con su cantidad.
    Process {
        id: scan
        command: ["sh", "-c", 'find "$@" -name ".*" -prune -o -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" -o -iname "*.bmp" \\) -printf "%h\\n" | sort | uniq -c', "sh", ...root.folders]
        stdout: StdioCollector {
            onStreamFinished: {
                const roots = root.folders;
                const list = text.split("\n").filter(l => l.trim()).map(l => {
                    const m = l.match(/^\s*(\d+)\s(.*)$/);
                    const path = m[2];
                    const r = roots.find(x => path === x || path.startsWith(x + "/")) ?? "";
                    const rel = path.slice(r.length + 1);
                    return { path, count: +m[1], name: rel || r.split("/").pop() };
                });
                list.sort((a, b) => (roots.includes(b.path) - roots.includes(a.path)) || a.name.localeCompare(b.name));
                if (root.only) {
                    const sel = list.filter(d => d.name === root.only);
                    if (sel.length) { root.dirs = sel; root.dir = sel[0].path; return; }
                }
                root.dirs = list;
                const curDir = root.current.slice(0, root.current.lastIndexOf("/"));
                root.dir = (list.find(d => d.path === curDir) ?? list[0])?.path ?? "";
            }
        }
    }
    onShownChanged: if (shown && folders.length) scan.running = true

    // ── Vista previa de la paleta (sólo con color dinámico) ──
    property string selected: ""      // imagen bajo el cursor de la grilla
    property var paletteCache: ({})   // path -> paleta; vive mientras viva el shell
    readonly property var preview: paletteCache[selected] ?? null
    // ponytail: el caché no se vacía al cambiar de tema (claro/oscuro); reabrir
    // tras un reload de qs lo limpia. Invalidar por tema si molesta.
    onSelectedChanged: if (ShellCfg.color === "dynamic" && selected && !paletteCache[selected]) previewDelay.restart()
    Timer {   // al recorrer la grilla con flechas no se lanza un proceso por celda
        id: previewDelay
        interval: 150
        onTriggered: if (!palProc.running) { palProc.target = root.selected; palProc.running = true }
    }
    Process {
        id: palProc
        property string target: ""
        command: [Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper-palette.py", "--preview", target]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.paletteCache = Object.assign({}, root.paletteCache, { [palProc.target]: JSON.parse(text) }); }
                catch (e) {}
                if (root.selected !== palProc.target && !root.paletteCache[root.selected]) previewDelay.restart();
            }
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.only = ""; root.shown = !root.shown }
        function close(): void { root.shown = false; root.only = "" }
        // Abre mostrando sólo una carpeta (p. ej. "andes"), para capturas sin lo personal.
        function showOnly(name: string): void { root.only = name; root.shown = true }
    }

    FileView {
        path: Tokens.hyprSettings + "wallpaper.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const w = JSON.parse(text());
                const home = Quickshell.env("HOME");
                root.folders = (w.folders ?? []).map(f => f.replace(/^~/, home));
                const mon = w.monitors?.[Hyprland.focusedMonitor?.name] ?? Object.values(w.monitors ?? {})[0];
                root.current = mon?.path ?? "";
            } catch (e) { root.folders = []; }
        }
    }

    Process { id: apply }

    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-wallpaper"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            function choose(path) {
                root.current = path;
                apply.command = [Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper-set.sh", path];
                apply.running = true;
                root.shown = false;
            }

            Rectangle {
                anchors.fill: parent
                color: Tokens.tokenColor("bg", 0.55)
                TapHandler { onTapped: root.shown = false }
            }

            Card {
                id: card
                anchors.centerIn: parent
                width: Math.min(parent.width - 120, 1180)
                height: Math.min(parent.height - 160, 760)
                padding: 18
                stripeColor: "transparent"
                // El clic dentro de la tarjeta no cierra (lo come antes que el velo).
                TapHandler {}

                Caption { id: title; text: "Wallpaper · " + grid.count + " imágenes" }

                Row {
                    anchors { right: parent.right; verticalCenter: title.verticalCenter }
                    spacing: 6
                    visible: ShellCfg.color === "dynamic" && root.preview !== null
                    Caption { anchors.verticalCenter: parent.verticalCenter; text: "Paleta"; rightPadding: 4 }
                    Repeater {
                        model: ["bg", "surface", "text_muted", "text", "accent", "accent2"]
                        Rectangle {
                            required property string modelData
                            width: 18; height: 18; radius: 9
                            color: root.preview?.[modelData] ?? "transparent"
                            border.width: 1
                            border.color: Tokens.tokenColor("textMuted", 0.5)
                        }
                    }
                }

                // Carpetas. ListView horizontal: si son muchas, se desliza.
                ListView {
                    id: chips
                    anchors { top: title.bottom; topMargin: 10; left: parent.left; right: parent.right }
                    height: 28
                    orientation: ListView.Horizontal
                    spacing: 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.dirs
                    currentIndex: root.dirs.findIndex(d => d.path === root.dir)
                    highlightFollowsCurrentItem: false
                    onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                    delegate: Rectangle {
                        id: chip
                        required property var modelData
                        required property int index
                        readonly property bool on: modelData.path === root.dir
                        width: chipText.implicitWidth + 20
                        height: 28
                        radius: Tokens.innerRadius
                        color: on ? Tokens.accent : (chipHover.hovered ? Tokens.tokenColor("textMuted", 0.14) : "transparent")
                        border.width: on ? 0 : 1
                        border.color: Tokens.tokenColor("textMuted", 0.45)
                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            font.family: Tokens.fontFamily; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: chip.on ? Tokens.surface : Tokens.text
                            text: chip.modelData.name + "  " + chip.modelData.count
                        }
                        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.dir = chip.modelData.path }
                    }
                }

                GridView {
                    id: grid
                    anchors { top: chips.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
                    clip: true
                    focus: true
                    readonly property int cols: Math.max(1, Math.floor(width / 280))
                    cellWidth: Math.floor(width / cols)
                    cellHeight: Math.round(cellWidth * 0.62)
                    highlightMoveDuration: 80
                    keyNavigationWraps: true
                    boundsBehavior: Flickable.StopAtBounds

                    model: FolderListModel {
                        id: files
                        folder: root.dir ? "file://" + root.dir : ""
                        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp",
                                      "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
                        showDirs: false
                        sortField: FolderListModel.Name
                        onStatusChanged: if (status === FolderListModel.Ready) {
                            const i = indexOf("file://" + root.current);
                            grid.currentIndex = i >= 0 ? i : 0;
                            grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
                        }
                    }

                    Keys.onEscapePressed: root.shown = false
                    Keys.onReturnPressed: win.choose(files.get(currentIndex, "filePath"))
                    Keys.onEnterPressed: win.choose(files.get(currentIndex, "filePath"))
                    Keys.onPressed: ev => {
                        if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) {
                            root.pickDir(chips.currentIndex + (ev.key === Qt.Key_Tab ? 1 : -1));
                            ev.accepted = true;
                            return;
                        }
                        const m = { [Qt.Key_H]: Qt.Key_Left, [Qt.Key_L]: Qt.Key_Right, [Qt.Key_K]: Qt.Key_Up, [Qt.Key_J]: Qt.Key_Down };
                        if (m[ev.key] === undefined) return;
                        if (m[ev.key] === Qt.Key_Left) moveCurrentIndexLeft();
                        else if (m[ev.key] === Qt.Key_Right) moveCurrentIndexRight();
                        else if (m[ev.key] === Qt.Key_Up) moveCurrentIndexUp();
                        else moveCurrentIndexDown();
                        ev.accepted = true;
                    }

                    delegate: Item {
                        id: cell
                        required property int index
                        required property string filePath
                        required property string fileName
                        readonly property bool sel: GridView.isCurrentItem
                        onSelChanged: if (sel) root.selected = filePath
                        readonly property bool active: filePath === root.current
                        width: grid.cellWidth; height: grid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            radius: Tokens.innerRadius + 2
                            color: Tokens.tokenColor("text", 0.05)
                            border.width: cell.sel ? 3 : cell.active ? 2 : 0
                            border.color: cell.sel ? Tokens.accent2 : Tokens.textMuted
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: parent.border.width
                                source: "file://" + cell.filePath
                                sourceSize.width: 400   // miniatura: no decodificar la foto entera
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }
                            // Nombre sólo en la seleccionada: la grilla es para mirar.
                            Rectangle {
                                visible: cell.sel
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: parent.border.width }
                                height: 26
                                color: Tokens.tokenColor("bg", 0.8)
                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideMiddle
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 12
                                    color: Tokens.text
                                    text: (cell.active ? "● " : "") + cell.fileName
                                }
                            }
                        }
                        HoverHandler { onHoveredChanged: if (hovered) grid.currentIndex = cell.index }
                        TapHandler { onTapped: win.choose(cell.filePath) }
                    }
                }
            }
        }
    }
}
