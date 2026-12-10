// Escuadra de acento de 12 px para las esquinas de Card (capa hud). flipX/flipY la
// voltean: sin flip = esquina arriba-derecha; ambos = abajo-izquierda.
import QtQuick

Item {
    id: br
    property bool flipX: false
    property bool flipY: false
    width: 12; height: 12
    Rectangle {   // tramo horizontal
        x: 0; y: br.flipY ? br.height - height : 0
        width: br.width; height: 2
        color: Tokens.tokenColor("accent", 0.85)
    }
    Rectangle {   // tramo vertical
        x: br.flipX ? 0 : br.width - width; y: 0
        width: 2; height: br.height
        color: Tokens.tokenColor("accent", 0.85)
    }
}
