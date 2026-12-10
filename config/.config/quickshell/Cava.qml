pragma Singleton
// Espectro de audio para Visualizer.qml. Un solo proceso cava para todas las barras
// (cava-bar.conf, entrada pipewire). Corre SÓLO mientras algo suena (Media.playing)
// y la barra es la de Quickshell; si no, cero CPU.
// Sin cava instalado: available = false y el visualizador no aparece
// (instalar con: sudo pacman -S cava).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property int count: 18
    property var values: Array(18).fill(0)
    property bool available: true
    readonly property bool active: available && Media.playing && ShellCfg.bar === "quickshell"

    Process {
        id: proc
        running: root.active
        command: ["sh", "-c", "command -v cava >/dev/null 2>&1 || exit 127; exec cava -p \"$1\"",
                  "sh", Quickshell.shellDir + "/cava-bar.conf"]
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(";");
                const out = new Array(root.count);
                for (let i = 0; i < root.count; i++) out[i] = Math.min(1, (parseInt(v[i]) || 0) / 100);
                root.values = out;
            }
        }
        onExited: code => {
            if (code === 127) { root.available = false; console.warn("Cava: cava no está instalado; visualizador apagado"); }
            root.values = Array(root.count).fill(0);
        }
    }
}
