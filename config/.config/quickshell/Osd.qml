// OSD de volumen y mute (reemplaza a swayosd). Lee PipeWire directo: aparece
// con CUALQUIER cambio de volumen del sink por defecto, no sólo con las teclas
// XF86 (también con los knobs del LPD8 o pavucontrol). Mute del micrófono igual.
// Va en el monitor enfocado, sin input (no roba clicks) y sin reservar espacio.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

Scope {
    id: osd

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    property bool shown: false
    property bool micMode: false   // true = el último cambio fue el mute del mic

    // Sin tracker, PipeWire no publica volume/muted de los nodos.
    PwObjectTracker { objects: [osd.sink, osd.source] }

    // Al arrancar y al cambiar de dispositivo (p.ej. auriculares BT) las
    // propiedades pasan de "sin cargar" a su valor real: eso no es un cambio del
    // usuario. Se arma el OSD medio segundo después de cada cambio de nodo.
    property bool armed: false
    Timer { id: arm; interval: 500; running: true; onTriggered: osd.armed = true }
    onSinkChanged: { armed = false; arm.restart() }
    onSourceChanged: { armed = false; arm.restart() }

    function pop(mic) {
        if (!armed) return;
        if (Hub.active) { Hub.showOsd(mic); return }   // lo dibuja el notch
        micMode = mic;
        shown = true;
        hide.restart();
    }
    Timer { id: hide; interval: 1500; onTriggered: osd.shown = false }

    Connections {
        target: osd.sink?.audio ?? null
        function onVolumeChanged() { osd.pop(false) }
        function onMutedChanged() { osd.pop(false) }
    }
    Connections {
        target: osd.source?.audio ?? null
        function onMutedChanged() { osd.pop(true) }
    }

    LazyLoader {
        active: osd.shown

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
            anchors.bottom: true
            margins.bottom: 120
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-osd"
            mask: Region {}
            color: "transparent"
            implicitWidth: card.width + card.shadowMargin * 2
            implicitHeight: card.height + card.shadowMargin * 2

            Card {
                id: card
                frameRole: "osd"
                x: card.shadowMargin; y: card.shadowMargin
                width: 340; height: 64
                // Mute = acento secundario (el naranjo de baliza en whiteout).
                stripeColor: osdRow.muted ? Tokens.accent2 : Tokens.accent
                OsdContent { id: osdRow; anchors.fill: parent; micMode: osd.micMode }
            }
        }
    }
}
