pragma Singleton
// Reproductor MPRIS "actual", compartido por el dashboard y el notch: el que esté
// sonando; si ninguno, el primero. MPRIS no empuja la posición, así que mientras
// suena se pide cada segundo (positionChanged) para las barras de progreso.
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property MprisPlayer player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) ?? ps[0] ?? null;
    }
    readonly property bool playing: player?.isPlaying ?? false

    Timer {
        running: root.playing
        interval: 1000; repeat: true
        onTriggered: root.player.positionChanged()
    }
}
