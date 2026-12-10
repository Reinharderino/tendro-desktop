pragma Singleton
// Estado del notch como hub (idea de Ambxst): con la barra de Quickshell activa,
// el OSD, las notificaciones y el dashboard se dibujan DENTRO del notch del
// monitor enfocado en vez de en ventanas sueltas. Con la barra waybar, `active`
// es false y Osd/Notifications/Dashboard vuelven a sus ventanas de siempre.
// Las fuentes no cambian: Osd.qml detecta el volumen, Notifs.qml las notificaciones.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property bool active: ShellCfg.bar === "quickshell"

    // dashboard y launcher son excluyentes: abrir uno cierra el otro.
    property bool dashboard: false
    // Página de detalle del dashboard ("" = la principal, "bt" = Bluetooth, "mixer").
    property string dashPage: ""
    property bool launcher: false
    // Modo con el que abre el launcher: "apps" (SUPER+SPACE) o "clip" (SUPER+SHIFT+V).
    property string launcherMode: "apps"
    onDashboardChanged: { if (dashboard) launcher = false; else dashPage = "" }
    onLauncherChanged: if (launcher) dashboard = false

    // `qs ipc call launcher toggle` (SUPER+SPACE con la barra de Quickshell).
    IpcHandler {
        target: "launcher"
        function toggle(): void { root.launcherMode = "apps"; root.launcher = !root.launcher }
        // Directo al portapapeles; si ya está abierto en ese modo, lo cierra.
        function clip(): void {
            const open = root.launcher && root.launcherMode === "clip";
            root.launcherMode = "clip";
            root.launcher = !open;
        }
        function close(): void { root.launcher = false }
    }

    property bool osd: false
    property bool osdMic: false
    function showOsd(mic) {
        osdMic = mic;
        osd = true;
        osdTimer.restart();
    }
    Timer { id: osdTimer; interval: 1500; onTriggered: root.osd = false }
}
