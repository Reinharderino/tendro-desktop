// Dashboard lateral (idea de Ambxst, código propio). Sólo con la barra waybar;
// con la de Quickshell el mismo contenido (DashboardContent) se abre en el notch. Reemplaza al centro de
// control de swaync en SUPER+N: reloj y calendario, medios (MPRIS), audio,
// toggles rápidos e historial de notificaciones.
// Se abre con `qs ipc call dashboard toggle`; se cierra con Esc, SUPER+N o
// clic afuera (HyprlandFocusGrab).
// Fuera a propósito: clima (pide API y red) y monitor del sistema (ya está en waybar).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth

Scope {
    id: dash
    property bool shown: false
    onShownChanged: if (!shown) Hub.dashPage = ""

    IpcHandler {
        target: "dashboard"
        // Con el notch activo (barra de Quickshell) el dashboard se abre dentro de él.
        function toggle(): void { if (Hub.active) Hub.dashboard = !Hub.dashboard; else dash.shown = !dash.shown }
        function close(): void { Hub.dashboard = false; dash.shown = false }
        // Abre el dashboard directo en la página de Bluetooth.
        function bluetooth(): void { if (Hub.active) Hub.dashboard = true; else dash.shown = true; Hub.dashPage = "bt" }
        // Directo al mezclador por aplicación (clic en el volumen de la barra).
        function mixer(): void { if (Hub.active) Hub.dashboard = true; else dash.shown = true; Hub.dashPage = "mixer" }
        function weather(): void { if (Hub.active) Hub.dashboard = true; else dash.shown = true; Hub.dashPage = "weather" }
    }

    LazyLoader {
        active: dash.shown && !Hub.active

        PanelWindow {
            id: panel
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors { top: true; right: true; bottom: true }
            margins { top: 8; right: 8; bottom: 8 }
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-dashboard"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            color: "transparent"
            implicitWidth: 440
            // Input sólo sobre el contenido: un clic en la parte vacía de abajo cuenta
            // como "afuera" y el focus grab cierra el panel, en vez de comerse el clic.
            mask: Region { item: col }

            HyprlandFocusGrab {
                windows: [panel]
                active: true
                onCleared: dash.shown = false
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: Hub.dashPage !== "" ? Hub.dashPage = "" : dash.shown = false

                Flickable {
                    id: flick
                    anchors.fill: parent
                    anchors.margins: 22   // margen para la sombra de las tarjetas
                    contentHeight: col.implicitHeight
                    clip: false
                    boundsBehavior: Flickable.StopAtBounds

                    DashboardStack {
                        id: col
                        width: flick.width
                    }
                }
            }
        }
    }
}
