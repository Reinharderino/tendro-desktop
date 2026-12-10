pragma Singleton
// Estado de sesión compartido entre la barra y el dashboard.
// Cafeína: mientras está activa, hypridle no bloquea ni apaga pantallas. El
// IdleInhibitor necesita una superficie viva aunque nada esté abierto: ventana
// de 0 px sin input.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Singleton {
    id: root
    property bool caffeine: false
    // Menú de sesión abierto (SessionMenu.qml); lo prenden la barra y el IPC `session`.
    property bool menu: false

    // Grabación de pantalla (scripts/record.sh): avisa por `qs ipc call record
    // started|stopped`. Al arrancar qs se mira el pidfile por si ya había una.
    // ponytail: si gpu-screen-recorder muere solo, el punto queda hasta el
    // próximo clic (record.sh ve el pid muerto y arranca otra); vigilar el pid
    // cada segundo si llega a pasar.
    property bool recording: false
    property double recordStart: 0
    property int recordSecs: 0
    readonly property string recordElapsed: {
        const s = recordSecs;
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function toggleRecording() {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/record.sh", "area"]);
    }

    IpcHandler {
        target: "record"
        function started(): void { root.recordStart = Date.now(); root.recordSecs = 0; root.recording = true }
        function stopped(): void { root.recording = false }
    }
    Timer {
        interval: 1000; repeat: true; running: root.recording
        onTriggered: root.recordSecs = Math.round((Date.now() - root.recordStart) / 1000)
    }
    Process {
        running: true
        command: ["sh", "-c", 'f="${XDG_RUNTIME_DIR:-/tmp}/record.pid"; read -r p _ < "$f" && kill -0 "$p" && stat -c %Y "$f"']
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "") {
                root.recordStart = Number(text.trim()) * 1000;
                root.recordSecs = Math.round((Date.now() - root.recordStart) / 1000);
                root.recording = true;
            }
        }
    }

    PanelWindow {
        id: inhibitorWin
        implicitWidth: 0; implicitHeight: 0
        color: "transparent"
        mask: Region {}
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "qs-inhibitor"
        IdleInhibitor { enabled: root.caffeine; window: inhibitorWin }
    }
}
