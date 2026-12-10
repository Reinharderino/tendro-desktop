// Audio en la barra (el `pulseaudio` de waybar): % + icono de salida y % del mic.
// Rueda ±5 % (tope 100 %), clic = mezclador del dashboard (volumen por app),
// derecho = mute, medio = pavucontrol.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

BarButton {
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property real vol: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    PwObjectTracker { objects: [sink, source] }

    fg: muted ? Tokens.accent2 : Tokens.text
    icon: muted ? "\u{F075F}" : vol < 0.34 ? "\u{F057F}" : vol < 0.67 ? "\u{F0580}" : "\u{F057E}"
    label: (muted ? "MUTE" : Math.round(vol * 100) + "%")
         + "  " + (micMuted ? "\u{F036D}" : "\u{F036C} " + Math.round((source?.audio?.volume ?? 0) * 100) + "%")

    tooltip: "Clic: mezclador · derecho: silenciar · medio: pavucontrol"
    onClicked: Quickshell.execDetached(["qs", "ipc", "call", "dashboard", "mixer"])
    onMiddleClicked: Quickshell.execDetached(["pavucontrol"])
    onRightClicked: if (sink) sink.audio.muted = !sink.audio.muted
    onScrolled: dir => { if (sink) sink.audio.volume = Math.max(0, Math.min(1, vol + dir * 0.05)) }
}
