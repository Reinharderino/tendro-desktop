// Pantalla de bloqueo en Quickshell (ext-session-lock + PAM). Alternativa a
// hyprlock con la forma y la paleta del shell; hyprlock sigue instalado y es el
// que usan SUPER+L e hypridle hasta que se cambien a mano.
//
//   qs ipc call lock lock
//
// PAM usa /etc/pam.d/hyprlock (el mismo stack que hyprlock: incluye login).
// Si qs muere estando bloqueado, Hyprland deja la sesión BLOQUEADA (es lo
// correcto). Rescate desde otra TTY (Ctrl+Alt+F3):  loginctl unlock-session
// ponytail: sólo contraseña; huella o mensajes de PAM cuando hagan falta.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

Scope {
    id: root
    property string pending: ""
    property bool failed: false
    property var wallpapers: ({})   // monitor -> { path, animated } (wallpaper.json)
    // Id más alto al bloquear: las notificaciones con id mayor llegaron bloqueado.
    // Las ids del servidor son crecientes, así que no hace falta guardar la lista.
    property int lockedAtId: 0
    readonly property var newApps: sessionLock.locked
        ? Notifs.history.values.filter(n => n.id > lockedAtId && !Notifs.ephemeral(n)).map(n => n.appName)
        : []

    function submit(password) {
        if (pam.active) return;
        pending = password;
        failed = false;
        pam.start();
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            if (sessionLock.locked) return;
            root.failed = false;
            root.lockedAtId = Math.max(0, ...Notifs.history.values.map(n => n.id));
            sessionLock.locked = true;
        }
    }

    PamContext {
        id: pam
        config: "hyprlock"
        onPamMessage: if (responseRequired) respond(root.pending)
        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success) sessionLock.locked = false;
            else root.failed = true;
        }
        onError: { root.pending = ""; root.failed = true }
    }

    FileView {
        path: Tokens.hyprSettings + "wallpaper.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.wallpapers = JSON.parse(text()).monitors ?? {}; }
            catch (e) { root.wallpapers = {}; }
        }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            id: surface
            color: Tokens.bg

            LockSurface {
                anchors.fill: parent
                // Los animados los maneja swww y no son una imagen: fondo plano.
                wallpaper: {
                    const w = root.wallpapers[surface.screen?.name];
                    return w && !w.animated ? w.path : "";
                }
                busy: pam.active
                failed: root.failed
                newApps: root.newApps
                onSubmit: password => root.submit(password)
            }
        }
    }
}
