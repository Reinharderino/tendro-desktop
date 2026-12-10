pragma Singleton
// Tokens del tema activo para todos los componentes de Quickshell.
// (No se llama Palette: choca con el tipo Palette de QtQuick y queda undefined.)
//
// NO tiene colores propios: lee los mismos dos archivos que ya reparte el design
// system al aplicar un tema (TendroSettings via theme.sh), así Quickshell sigue a
// los 7 temas sin que theme.sh sepa que existe:
//   · settings/theme.css      -> los 7 tokens semánticos (@define-color)
//   · settings/appearance.json -> forma: rounding y border_size
// Se descartó leer themes.json: no trae los temas built-in (freeride) y su
// `active` es el tema *elegido*, no el renderizado. theme.css es lo renderizado.
// Todos los FileView tienen watchChanges: un cambio de tema repinta en vivo.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Fallback = whiteout. Sólo se ve si theme.css no existe o viene corrupto.
    property color bg: "#eef1f3"
    property color surface: "#ffffff"
    property color text: "#14171a"
    property color textMuted: "#6b7480"
    property color accent: "#1a63bd"
    property color accent2: "#d93c05"
    property color border: "#14171a"
    // Sólo la forma hud los distingue (hud_palette.json); fuera de hud derivan del tema.
    property color panel: Qt.rgba(text.r, text.g, text.b, 0.04)
    property color track: Qt.rgba(textMuted.r, textMuted.g, textMuted.b, 0.25)

    property int rounding: 4
    property int borderSize: 3

    // Tema renderizado: sale del comentario "Tema: <nombre>" que escribe
    // render_theme_css en theme.css. Selecciona la forma en shapes.json.
    property string theme: "whiteout"
    property var shapes: ({})
    // Alto de la barra: el "height" del bar.jsonc del tema en waybar (theme.sh ya
    // mueve ese symlink), así las dos barras miden lo mismo y alternar no corre ventanas.
    // OJO: waybar CRECE por contenido, ese height es sólo el mínimo. La altura real la
    // fijan los pins del dock (bar.pin): whiteout dice 42 y mide 67. barTotal replica
    // ese cálculo para que alternar de barra no corra las ventanas.
    property int barHeight: 42
    readonly property var bar: shape.bar ?? ({ style: "islands", alpha: 1, top: 6, bottom: 11, skew: false,
                                              pin: { size: 26, padX: 12, padY: 4, marginY: 2 } })
    readonly property bool barIslands: bar.style === "islands"
    // Alto del contenido de una isla: línea del glifo (~1.3 em) + padding + margen + borde.
    readonly property int islandHeight: Math.ceil(bar.pin.size * 1.3) + 2 * bar.pin.padY + 2 * bar.pin.marginY
                                        + (barIslands ? 2 * shape.border : 0)
    readonly property int barTotal: Math.max(barHeight,
        barIslands ? bar.top + islandHeight + bar.bottom : islandHeight + (bar.edgeSize ?? 0))
    readonly property var baseShape: shapes[theme] ?? shapes["whiteout"]
        ?? ({ radius: 0, border: 2, borderColor: "text", stripe: 6,
              shadow: { x: 5, y: 5, blur: 0, color: "accent", alpha: 1.0 } })
    // Capa "suave" (shapes.json _soft, se elige en shell.json `shape`): pisa la forma
    // del tema y conserva su paleta y bar.pin. Su sombra es más tenue en temas claros.
    readonly property bool soft: ShellCfg.shape === "soft" && shapes["_soft"] !== undefined
    // Capa "hud" (shapes.json _hud, shell.json shape: hud): claro, recto, bisel 45° en
    // los marcos, sombra suave de elevación, barras segmentadas. Mismo mecanismo que
    // _soft pero siempre opaca (sin vidrio).
    readonly property bool hud: ShellCfg.shape === "hud" && shapes["_hud"] !== undefined
    readonly property int bevel: shape.bevel ?? 0
    readonly property bool segmented: shape.segments ?? false
    readonly property bool isLight: (0.2126 * surface.r + 0.7152 * surface.g + 0.0722 * surface.b) > 0.5
    readonly property var shape: {
        if (!soft && !hud) return baseShape;
        const o = shapes[hud ? "_hud" : "_soft"];
        // hud usa la tinta (slate) como color de sombra en temas claros; en oscuros la
        // tinta es casi blanca y la sombra salía blanca: ahí va negra.
        const shColor = hud && !isLight ? "black" : o.shadow.color;
        const sh = Object.assign({}, o.shadow, { color: shColor, alpha: isLight ? o.shadow.alphaLight : o.shadow.alpha });
        // Vidrio sólo si el tema trae blur (glass); si no, la translucidez sin blur se
        // lee lavada: superficie opaca con el resto de la capa (radios, borde, sombra).
        const alpha = !hud && baseShape.glass ? o.surfaceAlpha : 1;
        const bar = Object.assign({}, baseShape.bar ?? {}, o.bar, { pin: (baseShape.bar ?? {}).pin, alpha: alpha });
        return Object.assign({}, baseShape, o, { shadow: sh, bar: bar, surfaceAlpha: alpha });
    }
    // Radio de lo que va DENTRO de una tarjeta (filas, chips, botones, workspace
    // activo): concéntrico con la tarjeta en la capa suave; tope 3 px en la clásica.
    readonly property int innerRadius: shape.innerRadius ?? Math.min(3, shape.radius)

    // Fuente principal del tema: la primera de font-family en el style.css de
    // waybar, que theme.sh ya apunta al tema activo (cada tema usa otra).
    property string themeFont: "Mona Sans Display Condensed"
    // Forma hud: tres fuentes propias (shapes.json _hud.fonts: ui, data, display). Si una
    // no está instalada (Qt.fontFamilies), se usa la del tema: nunca texto en fuente rota.
    // Fuentes nuevas: fc-cache -f y reiniciar quickshell (la lista se lee al arrancar).
    readonly property var hudFonts: hud ? (shape.fonts ?? ({})) : ({})
    readonly property var installedFonts: Qt.fontFamilies()
    function pickFont(name, fallback) { return name && installedFonts.indexOf(name) >= 0 ? name : fallback }
    readonly property string fontFamily: pickFont(hudFonts.ui, themeFont)      // texto de interfaz
    readonly property string dataFont: pickFont(hudFonts.data, fontFamily)     // números y datos
    readonly property string displayFont: pickFont(hudFonts.display, fontFamily) // títulos grandes
    readonly property string iconFont: "Symbols Nerd Font"

    // Nombre de token (de shapes.json) -> color. "black" es la única constante.
    function tokenColor(name, alpha) {
        const c = name === "black" ? Qt.rgba(0, 0, 0, 1) : root[name === "text_muted" ? "textMuted" : name];
        return Qt.rgba(c.r, c.g, c.b, alpha ?? 1);
    }

    readonly property string hyprSettings: Quickshell.env("HOME") + "/.config/hypr/settings/"

    // Color dinámico (shell.json color: dynamic): los 7 tokens de dynamic.json, que
    // scripts/wallpaper-palette.py saca del wallpaper, pisan a los de theme.css. La
    // forma (theme, shapes.json) sigue siendo la del tema. applyColors rehace todo
    // desde los dos textos guardados, así el orden de carga no importa.
    property string themeCss: ""
    property var dynamic: ({})
    readonly property bool dynamicOn: ShellCfg.color === "dynamic"
    onDynamicOnChanged: applyColors()
    onHudChanged: applyColors()
    // Paleta fija de la forma hud (hypr/settings/hud_palette.json, la misma que lee
    // hyprland.lua): con shape hud pisa al tema y al color dinámico. Fallback = mismos valores.
    property var hudPalette: ({ bg: "#EEF1F5", surface: "#FFFFFF", panel: "#F8FAFC", track: "#E2E8F0",
                                border: "#CBD5E1", text: "#0F172A", text_muted: "#475569",
                                accent: "#D97706", accent2: "#0284C7" })
    function applyColors() {
        parseCss(themeCss);
        root.panel = Qt.rgba(root.text.r, root.text.g, root.text.b, 0.04);
        root.track = Qt.rgba(root.textMuted.r, root.textMuted.g, root.textMuted.b, 0.25);
        if (hud) {
            const src = hudPalette.source ?? "theme";
            if (src === "fixed") {
                const keys = { bg: "bg", surface: "surface", panel: "panel", track: "track", border: "border",
                               text: "text", text_muted: "textMuted", accent: "accent", accent2: "accent2" };
                for (const k in keys)
                    if (/^#[0-9a-fA-F]{6}$/.test(hudPalette[k] ?? "")) root[keys[k]] = hudPalette[k];
            } else {
                // theme (ya cargado por parseCss) o dynamic (pisa con dynamic.json).
                if (src === "dynamic") applyDynamic();
                // El token `border` de los temas es la tinta (whiteout: casi negro): para la
                // estructura se deriva de superficie y texto, igual que panel y track.
                root.panel  = mix(root.surface, root.bg, 0.55);
                root.track  = mix(root.surface, root.text, 0.10);
                root.border = mix(root.surface, root.text, 0.20);
            }
            hudOutTimer.restart();
            return;
        }
        if (!dynamicOn) return;
        applyDynamic();
    }
    function applyDynamic() {
        const keys = { bg: "bg", surface: "surface", text: "text", text_muted: "textMuted",
                       accent: "accent", accent2: "accent2", border: "border" };
        for (const k in keys)
            if (/^#[0-9a-fA-F]{6}$/.test(dynamic[k] ?? "")) root[keys[k]] = dynamic[k];
    }
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    function hex(c) {
        const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2);
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }

    // Paleta efectiva de hud -> settings/hud_active.json, para hyprland.lua (que no puede
    // leer theme.css: su Lua no trae `io`). Si cambió, `hyprctl reload` para que el borde,
    // la sombra y hyprbars sigan al tema. 400 ms de espera: un cambio de tema toca varios
    // archivos seguidos y así se escribe y recarga una sola vez.
    property string hudOutLast: ""
    Timer {
        id: hudOutTimer
        interval: 400
        onTriggered: {
            if (!root.hud) return;
            const out = JSON.stringify({
                _note: "Generado por Tokens.qml (forma hud). No editar: se reescribe al cambiar tema o paleta.",
                bg: root.hex(root.bg), surface: root.hex(root.surface), panel: root.hex(root.panel),
                track: root.hex(root.track), border: root.hex(root.border), text: root.hex(root.text),
                text_muted: root.hex(root.textMuted), accent: root.hex(root.accent), accent2: root.hex(root.accent2),
                shadow: root.isLight ? root.hex(root.text) : "#000000", light: root.isLight
            }, null, 2) + "\n";
            // Igual a lo último escrito, o (al arrancar) igual a lo que ya está en disco: nada que hacer.
            if (out === root.hudOutLast || (root.hudOutLast === "" && hudOut.text() === out)) {
                root.hudOutLast = out;
                return;
            }
            root.hudOutLast = out;
            hudOut.setText(out);
            hudReload.running = true;
        }
    }
    FileView { id: hudOut; path: root.hyprSettings + "hud_active.json"; blockLoading: true }
    Process { id: hudReload; command: ["hyprctl", "reload"] }

    function parseCss(css) {
        const keys = { bg: "bg", surface: "surface", text: "text", text_muted: "textMuted",
                       accent: "accent", accent2: "accent2", border: "border" };
        const re = /@define-color\s+(\w+)\s+(#[0-9a-fA-F]{6})\s*;/g;
        const t = /Tema:\s*([\w-]+)/.exec(css);
        if (t) root.theme = t[1];
        let m;
        while ((m = re.exec(css)) !== null)
            if (keys[m[1]] !== undefined) root[keys[m[1]]] = m[2];
    }

    FileView {
        path: root.hyprSettings + "theme.css"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { root.themeCss = text(); root.applyColors() }
    }

    FileView {
        path: root.hyprSettings + "hud_palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.hudPalette = Object.assign({}, root.hudPalette, JSON.parse(text())); } catch (e) {}
            root.applyColors();
        }
    }

    FileView {
        path: root.hyprSettings + "dynamic.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.dynamic = JSON.parse(text()); } catch (e) { root.dynamic = {}; }
            root.applyColors();
        }
    }

    // Wallpaper nuevo con color dinámico prendido: se regenera la paleta. El script
    // escribe dynamic.json (repinta Quickshell) y el reload le pasa el borde a Hyprland.
    Process {
        id: regen
        command: ["sh", "-c", "$HOME/.config/hypr/scripts/wallpaper-palette.py >/dev/null && hyprctl reload >/dev/null"]
    }
    FileView {
        path: root.hyprSettings + "wallpaper.json"
        watchChanges: true
        onFileChanged: if (root.dynamicOn) regen.running = true
    }

    FileView {
        path: root.hyprSettings + "appearance.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const a = JSON.parse(text());
                if (typeof a.rounding === "number") root.rounding = a.rounding;
                if (typeof a.border_size === "number") root.borderSize = a.border_size;
            } catch (e) {
                console.warn("Tokens: appearance.json ilegible, se queda la forma anterior:", e);
            }
        }
    }

    FileView {
        path: Quickshell.shellDir + "/shapes.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.shapes = JSON.parse(text()); }
            catch (e) { console.warn("Tokens: shapes.json ilegible:", e); }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/waybar/style.css"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const m = /font-family:\s*"([^"]+)"/.exec(text());
            if (m) root.themeFont = m[1];
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/waybar/theme-active.jsonc"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const m = /"height"\s*:\s*(\d+)/.exec(text());
            if (m) root.barHeight = parseInt(m[1]);
        }
    }
}
