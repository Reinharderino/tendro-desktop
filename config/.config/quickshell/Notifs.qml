pragma Singleton
// Servidor de notificaciones (reemplaza a swaync). Singleton porque lo leen dos
// vistas: los popups (Notifications.qml) y el historial del dashboard.
//
// Reglas calcadas de swaync/config.json, para que nada cambie al migrar:
//   · timeout por urgencia: baja 4 s, normal 8 s, crítica fija (0). Si la app
//     manda su propio timeout (-t), gana el de la app, igual que en swaync.
//   · No molestar: no salen popups salvo las críticas; todo queda en el historial.
//     Se activa SOLO mientras el workspace enfocado tiene una ventana en pantalla
//     completa (juego, video): el popup en la capa overlay tapaba el juego.
//   · Hint x-canonical-private-synchronous: la nueva REEMPLAZA a la anterior con
//     la misma clave (lpd8-launch lo usa para su OSD de knobs; sin esto girar un
//     knob apila una torre). Esas y las `transient` no quedan en el historial.
//   · Agrupado: una app = un popup. La nueva reemplaza en pantalla a la anterior
//     de la misma app (la vieja sigue en el historial) y el popup lleva la cuenta.
//     Las críticas no se agrupan: no deben quedar tapadas por una normal.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications

Singleton {
    id: root

    property bool dnd: false
    // Pantalla completa en el monitor enfocado = no molestar automático.
    readonly property bool fullscreen: Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false
    readonly property bool quiet: dnd || fullscreen
    // Popups visibles ahora. Se reasigna el array entero para que QML notifique.
    property var popups: []
    // appName -> cuántas llegaron desde que apareció su popup (para "· 3").
    property var counts: ({})
    readonly property var history: server.trackedNotifications

    readonly property string syncHint: "x-canonical-private-synchronous"

    function timeoutMs(n) {
        if (n.expireTimeout > 0) return n.expireTimeout * 1000;
        if (n.urgency === NotificationUrgency.Critical) return 0;
        return n.urgency === NotificationUrgency.Low ? 4000 : 8000;
    }

    // Lo efímero (OSD de lpd8, transient) se descarta al salir del popup: no es
    // algo que uno quiera encontrar después en el historial.
    function ephemeral(n) { return n.transient || n.hints[syncHint] !== undefined }

    function groupable(n) { return n.urgency !== NotificationUrgency.Critical }

    function removePopup(n) {
        popups = popups.filter(p => p !== n);
        if (counts[n.appName] !== undefined && !popups.some(p => p.appName === n.appName && groupable(p))) {
            const c = Object.assign({}, counts);
            delete c[n.appName];
            counts = c;
        }
    }

    // El popup terminó su tiempo (o se cerró a mano desde el popup).
    function popupDone(n) {
        removePopup(n);
        if (ephemeral(n)) n.dismiss();
    }

    function clearAll() {
        // Copia: dismiss() saca la notificación de trackedNotifications mientras iteramos.
        for (const n of [...history.values]) n.dismiss();
        popups = [];
    }

    // `qs ipc call notifs clear|toggleDnd|getDnd|setDnd <bool>` — para binds,
    // waybar y el módulo Shell de hypr-ajustes.
    IpcHandler {
        target: "notifs"
        function clear(): void { root.clearAll() }
        function toggleDnd(): void { root.dnd = !root.dnd }
        function getDnd(): bool { return root.dnd }
        function setDnd(on: bool): void { root.dnd = on }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true
        extraHints: [root.syncHint, "value"]

        onNotification: n => {
            n.tracked = true;
            // Recarga del config (keepOnReload): las notificaciones guardadas vuelven a
            // pasar por acá. Ya se mostraron; van directo al historial, sin popup.
            if (n.lastGeneration) return;
            const key = n.hints[root.syncHint];
            if (key !== undefined)
                for (const old of root.popups)
                    if (old !== n && old.hints[root.syncHint] === key) { root.removePopup(old); old.dismiss(); }
            if (root.quiet && n.urgency !== NotificationUrgency.Critical) {
                if (root.ephemeral(n)) n.dismiss();
                return;
            }
            let count = 1;
            if (root.groupable(n)) {
                const prev = root.popups.filter(p => p !== n && p.appName === n.appName && root.groupable(p));
                if (prev.length) count = (root.counts[n.appName] ?? 1) + 1;
                for (const old of prev) { root.removePopup(old); if (root.ephemeral(old)) old.dismiss(); }
                root.counts = Object.assign({}, root.counts, { [n.appName]: count });
            }
            root.popups = [n, ...root.popups.filter(p => p !== n)];
        }
    }
}
