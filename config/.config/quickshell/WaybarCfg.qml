pragma Singleton
// Lee waybar/config.jsonc y sus menu-file .xml para que el dock (y los menús de
// B3) tengan UNA sola fuente de verdad: un pin nuevo se agrega en config.jsonc y
// aparece en las dos barras. Cuando waybar se retire, estos archivos siguen siendo
// los datos del dock (se pueden mover, el formato no importa a nadie más).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var cfg: ({})
    // menu-file (ruta ya expandida) -> [{ id, label } | { separator: true }]
    property var menus: ({})

    readonly property string home: Quickshell.env("HOME")
    function expand(s) { return (s ?? "").replace(/\$HOME/g, home) }

    // JSONC -> JSON: quita // y /* */ FUERA de strings (config.jsonc tiene URLs
    // con "//" dentro de strings, un regex ingenuo las rompería) y comas colgantes.
    function stripJsonc(t) {
        let out = "", i = 0, inStr = false;
        while (i < t.length) {
            const c = t[i], n = t[i + 1];
            if (inStr) {
                out += c;
                if (c === "\\") { out += n; i += 2; continue; }
                if (c === '"') inStr = false;
                i++;
            } else if (c === '"') { inStr = true; out += c; i++; }
            else if (c === "/" && n === "/") { while (i < t.length && t[i] !== "\n") i++; }
            else if (c === "/" && n === "*") { i = t.indexOf("*/", i + 2); i = i < 0 ? t.length : i + 2; }
            else { out += c; i++; }
        }
        return out.replace(/,(\s*[}\]])/g, "$1");
    }

    function parseMenu(xml) {
        const items = [];
        const re = /<object class="(GtkMenuItem|GtkSeparatorMenuItem)" id="([^"]+)"\s*\/?>(?:\s*<property name="label">([^<]*)<\/property>)?/g;
        let m;
        while ((m = re.exec(xml)) !== null)
            items.push(m[1] === "GtkSeparatorMenuItem" ? { separator: true } : { id: m[2], label: m[3] ?? m[2] });
        return items;
    }

    // Entradas de menú listas para Menu.qml a partir de un módulo de waybar.
    function menuFor(mod) {
        const items = menus[expand(mod?.["menu-file"])] ?? [];
        const actions = mod?.["menu-actions"] ?? {};
        return items.map(it => it.separator ? it
            : { label: it.label, run: () => Quickshell.execDetached(["sh", "-c", expand(actions[it.id] ?? "")]) });
    }

    readonly property var menuFiles: {
        const files = new Set();
        for (const k in cfg) if (cfg[k]?.["menu-file"]) files.add(expand(cfg[k]["menu-file"]));
        return [...files];
    }

    FileView {
        path: root.home + "/.config/waybar/config.jsonc"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.cfg = JSON.parse(root.stripJsonc(text())); }
            catch (e) { console.warn("WaybarCfg: config.jsonc ilegible:", e); }
        }
    }

    Instantiator {
        model: root.menuFiles
        FileView {
            required property string modelData
            path: modelData
            onLoaded: {
                const m = Object.assign({}, root.menus);
                m[modelData] = root.parseMenu(text());
                root.menus = m;
            }
        }
    }
}
