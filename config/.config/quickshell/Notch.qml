// Notch como hub (idea de Ambxst, código propio). Cuelga del borde superior, al
// centro, y cambia de forma según lo que pase. Prioridad, de mayor a menor:
//
//   launcher   SUPER+SPACE o el botón de apps: LauncherView (reemplaza a anyrun)
//   dashboard  SUPER+N o clic en el reloj: DashboardContent entero
//   osd        volumen / mute (Osd.qml avisa vía Hub.showOsd)
//   media      hover o cambio de tema: ventana activa + reproductor (NotchMedia)
//   idle       reloj y una nota si algo suena
//
// Las notificaciones salen bajo la barra, a la derecha (Notifications.qml).
// Lo transitorio (dashboard, osd, asomo de tema) sale sólo en el notch del
// monitor enfocado; los demás se quedan en idle/hover.
// Pantalla completa: el notch reposando se oculta para no tapar el juego; el OSD
// y el dashboard sí aparecen (las notificaciones ya se silencian en Notifs).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: notch
    required property ShellScreen modelData
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
    readonly property bool focusedHere: Hyprland.focusedMonitor === monitor
    readonly property bool fullscreenHere: monitor?.activeWorkspace?.hasFullscreen ?? false

    readonly property var win: {
        const w = Hyprland.activeToplevel;
        return w && w.workspace?.monitor === monitor ? w : null;
    }

    // ── Vista actual ────────────────────────────────────────────────────────
    property bool peeking: false
    readonly property bool hovering: bodyHover.hovered && hoverDelay.done
    readonly property string view:
          focusedHere && Hub.launcher ? "launcher"
        : focusedHere && Hub.dashboard ? "dashboard"
        : focusedHere && Hub.osd ? "osd"
        : (hovering || (peeking && focusedHere)) && (win !== null || Media.player !== null) ? "media"
        : "idle"

    Timer { id: hoverDelay; property bool done: false; interval: 250; onTriggered: done = true }
    Connections {
        target: bodyHover
        function onHoveredChanged() { bodyHover.hovered ? hoverDelay.restart() : (hoverDelay.stop(), hoverDelay.done = false) }
    }
    Connections {
        target: Media.player
        function onTrackTitleChanged() {
            if (Media.player.trackTitle && !Notifs.fullscreen) { notch.peeking = true; peekTimer.restart() }
        }
    }
    Timer { id: peekTimer; interval: 3000; onTriggered: notch.peeking = false }

    // ── Ventana: tamaño máximo fijo y transparente; lo que crece es `body`.
    // Redimensionar una layer surface en cada frame de la animación tiembla. ──
    screen: modelData
    visible: !fullscreenHere || view === "osd" || view === "dashboard" || view === "launcher"
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore   // la barra ya reserva su alto
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-notch"
    // El launcher necesita las teclas YA (se escribe sin hacer clic): Exclusive.
    WlrLayershell.keyboardFocus: view === "launcher" ? WlrKeyboardFocus.Exclusive
                               : view === "dashboard" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    implicitWidth: 560
    implicitHeight: Math.round(modelData.height * 0.85)
    // Input sólo sobre el notch visible: el resto deja pasar los clics.
    mask: Region { item: body }

    // Clic afuera = cerrar. El grab se arma 150 ms DESPUÉS de abrir: el launcher
    // toma el teclado en Exclusive y ese cambio de foco, si el grab ya está activo,
    // lo libera al instante y el launcher se cerraba solo al abrirse.
    readonly property bool modal: view === "dashboard" || view === "launcher"
    property bool grabArmed: false
    onModalChanged: modal ? armGrab.restart() : (armGrab.stop(), grabArmed = false)
    Timer { id: armGrab; interval: 150; onTriggered: notch.grabArmed = true }
    HyprlandFocusGrab {
        windows: [notch]
        active: notch.modal && notch.grabArmed
        onCleared: { Hub.dashboard = false; Hub.launcher = false }
    }

    // Alto del notch reposando: hasta el borde inferior de las islas de la barra,
    // así se lee como una isla más que cuelga del borde.
    readonly property int restHeight: Tokens.barIslands ? Tokens.barTotal - Tokens.bar.bottom : Tokens.barTotal
    readonly property int pad: 14

    Item {
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: Math.min(notch.implicitWidth - 24, current.implicitWidth + notch.pad * 2)
        height: Math.min(notch.implicitHeight - 24, Math.max(notch.restHeight, current.implicitHeight + notch.pad * 2 + (notch.view === "idle" ? 0 : 4)))
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // La tarjeta sube 40 px por encima del borde: así el notch "nace" del borde
        // de la pantalla sin borde ni radio arriba (quedan fuera de la ventana).
        Card {
            id: shell
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            frameRole: notch.view === "dashboard" ? "panel" : ""   // marco externo sólo con el dashboard abierto
            height: parent.height + 40
            y: -40
            padding: 0
            stripeColor: "transparent"
        }

        HoverHandler { id: bodyHover }
        Keys.onEscapePressed: Hub.dashPage !== "" ? Hub.dashPage = "" : Hub.dashboard = false
        focus: notch.view === "dashboard"

        // Vista actual. Cada una es un Loader: sólo existe la que se ve.
        Item {
            id: current
            readonly property Item item: loader.item
            implicitWidth: item ? item.implicitWidth : 0
            implicitHeight: item ? item.implicitHeight : 0
            x: notch.pad
            y: notch.pad
            width: body.width - notch.pad * 2
            height: body.height - notch.pad * 2
            clip: true

            Loader {
                id: loader
                width: parent.width
                sourceComponent: ({ idle: idleView, media: mediaView, osd: osdView, dashboard: dashView, launcher: launcherView })[notch.view]
                // Fundido corto al cambiar de vista; el tamaño lo anima `body`.
                onLoaded: { item.opacity = 0; fadeIn.restart() }
                NumberAnimation { id: fadeIn; target: loader.item; property: "opacity"; to: 1; duration: 160 }
            }
        }
    }

    // ── Vistas ──────────────────────────────────────────────────────────────
    Component {
        id: idleView
        Item {
            SystemClock { id: clk; precision: SystemClock.Minutes }
            implicitWidth: idleRow.implicitWidth + 12
            implicitHeight: notch.restHeight - notch.pad * 2
            Row {
                id: idleRow
                anchors.centerIn: parent
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Tokens.dataFont
                    font.pixelSize: 17
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                    color: Tokens.text
                    text: Qt.formatTime(clk.date, "HH:mm")
                }
                Text {
                    visible: Media.playing
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Tokens.iconFont
                    font.pixelSize: 15
                    color: Tokens.accent
                    text: "\u{F075A}" // nf-md-music_note
                }
                Text {
                    visible: Notifs.quiet
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Tokens.iconFont
                    font.pixelSize: 14
                    color: Tokens.textMuted
                    text: "\u{F009B}" // bell_off: no molestar (manual o por pantalla completa)
                }
            }
            TapHandler { onTapped: Hub.dashboard = true }
        }
    }

    Component {
        id: mediaView
        NotchMedia {
            win: notch.win
            implicitWidth: 400
        }
    }

    Component {
        id: osdView
        OsdContent {
            micMode: Hub.osdMic
            implicitWidth: 320
            implicitHeight: 36
        }
    }

    Component {
        id: launcherView
        LauncherView {}
    }

    Component {
        id: dashView
        Flickable {
            implicitWidth: 440
            implicitHeight: Math.min(dash.implicitHeight, notch.implicitHeight - 24 - notch.pad * 2)
            contentHeight: dash.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            DashboardStack {
                id: dash
                nested: true
                width: parent.width
            }
        }
    }
}
