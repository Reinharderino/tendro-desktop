// Capa de marco EXTERNO (la "skin" de Aston Shell / border-image de CSS): se dibuja
// por FUERA de la tarjeta, `outset` px alrededor, sin tocar contenido ni clics.
// Dos modos (shapes.json -> <forma>.frame.<rol>.style):
//   hud       marco grueso por código: anillo con chaflanes grandes, pestaña superior
//             con rayado, franjas de peligro a la izquierda, refuerzo a la derecha y
//             pestaña inferior (como el panel del calendario de la referencia).
//   hud-thin  anillo fino + tira rayada arriba a la derecha (notificaciones, OSD).
//   skin      imagen 9-slice (BorderImage) de skins/, teñida con un token de color;
//             bordes en repeat para que rayas y patrones no se estiren.
// Card.qml la instancia según su `frameRole`.
import QtQuick
import QtQuick.Effects

Item {
    id: fl
    property var spec: ({})          // { style, color, outset, thickness, file, slice, tile }
    property int bevel: 10           // bisel de la tarjeta (los chaflanes del marco lo siguen)
    readonly property int o: spec.outset ?? 7
    readonly property int t: spec.thickness ?? 5
    readonly property color col: Tokens.tokenColor(spec.color ?? "accent", spec.alpha ?? 1)
    readonly property color cut: Tokens.bg   // color de los rayados: "agujeros" en el marco

    // ── Modo código (hud / hud-thin) ─────────────────────────────────────────
    Canvas {
        id: cv
        visible: (fl.spec.style ?? "") === "hud" || (fl.spec.style ?? "") === "hud-thin"
        anchors.fill: parent
        antialiasing: true
        readonly property bool thick: (fl.spec.style ?? "") === "hud"
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: requestPaint()
        Connections { target: fl; function onColChanged() { cv.requestPaint() } function onCutChanged() { cv.requestPaint() } function onSpecChanged() { cv.requestPaint() } }

        // Polígono con chaflanes: big = arriba-izq y abajo-der, small = las otras dos.
        function poly(g, x, y, w, h, big, small) {
            g.moveTo(x + big, y);
            g.lineTo(x + w - small, y);
            g.lineTo(x + w, y + small);
            g.lineTo(x + w, y + h - big);
            g.lineTo(x + w - big, y + h);
            g.lineTo(x + small, y + h);
            g.lineTo(x, y + h - small);
            g.lineTo(x, y + big);
            g.closePath();
        }
        function hatch(g, x, y, w, h, step, lw) {
            g.save();
            g.beginPath(); g.rect(x, y, w, h); g.clip();
            g.strokeStyle = fl.cut; g.lineWidth = lw;
            for (let i = x - h; i < x + w + h; i += step) {
                g.beginPath(); g.moveTo(i, y + h); g.lineTo(i + h, y); g.stroke();
            }
            g.restore();
        }

        onPaint: {
            const g = getContext("2d");
            g.reset();
            const W = width, H = height, t = fl.t;
            if (W < 40 || H < 40) return;
            const big = fl.bevel + fl.o + (thick ? 6 : 2), small = thick ? 4 : 2;
            const k = 0.4142 * t;   // corrección del chaflán interior (tan 22.5°)

            // Anillo: contorno exterior + interior, relleno par-impar.
            g.fillStyle = fl.col;
            g.fillRule = Qt.OddEvenFill;
            g.beginPath();
            cv.poly(g, 0, 0, W, H, big, small);
            cv.poly(g, t, t, W - 2 * t, H - 2 * t, Math.max(0, big - k), Math.max(0, small - k));
            g.fill();

            if (thick) {
                // Pestaña superior (55–80 % del ancho), trapecio con rayado.
                const tx0 = W * 0.55, tx1 = W * 0.80, th = t + 4;
                g.fillRule = Qt.WindingFill;
                g.beginPath();
                g.moveTo(tx0, 0); g.lineTo(tx1, 0); g.lineTo(tx1 - th, th); g.lineTo(tx0 + th, th); g.closePath();
                g.fill();
                cv.hatch(g, tx0 + th + 4, 1, (tx1 - tx0) * 0.45, th - 2, 6, 2);

                // Franjas de peligro a la izquierda (18–30 % del alto), más gruesas.
                const hy0 = H * 0.18, hy1 = H * 0.30, hw = t + 4;
                g.fillRect(0, hy0, hw, hy1 - hy0);
                cv.hatch(g, 0, hy0, hw, hy1 - hy0, 7, 3);

                // Refuerzo a la derecha (55–68 % del alto).
                g.fillRect(W - (t + 3), H * 0.55, t + 3, H * 0.13);

                // Pestaña inferior oscura (18–45 % del ancho).
                g.fillStyle = Qt.rgba(fl.col.r * 0.72, fl.col.g * 0.72, fl.col.b * 0.72, fl.col.a);
                g.beginPath();
                const bx0 = W * 0.18, bx1 = W * 0.45, bh = t + 3;
                g.moveTo(bx0 + bh, H - bh); g.lineTo(bx1 - bh, H - bh); g.lineTo(bx1, H); g.lineTo(bx0, H); g.closePath();
                g.fill();
            } else {
                // Tira rayada arriba a la derecha.
                const sw = Math.min(70, W * 0.22), sh = t + 3;
                g.fillRule = Qt.WindingFill;
                g.fillRect(W - small - 10 - sw, 0, sw, sh);
                cv.hatch(g, W - small - 10 - sw, 0, sw, sh, 5, 2);
            }
        }
    }

    // ── Modo skin (Aston): 9-slice desde skins/, teñido ──────────────────────
    BorderImage {
        id: skin
        visible: (fl.spec.style ?? "") === "skin" && status === Image.Ready
        anchors.fill: parent
        source: (fl.spec.style ?? "") === "skin" ? Qt.resolvedUrl(fl.spec.file ?? "skins/hud-frame.svg") : ""
        readonly property var sl: fl.spec.slice ?? [24, 24, 24, 24]   // izq, arriba, der, abajo
        border { left: skin.sl[0]; top: skin.sl[1]; right: skin.sl[2]; bottom: skin.sl[3] }
        horizontalTileMode: (fl.spec.tile ?? "repeat") === "repeat" ? BorderImage.Repeat : BorderImage.Stretch
        verticalTileMode: (fl.spec.tile ?? "repeat") === "repeat" ? BorderImage.Repeat : BorderImage.Stretch
        smooth: true
        layer.enabled: visible && (fl.spec.color ?? "") !== ""
        layer.effect: MultiEffect { colorization: 1.0; colorizationColor: fl.col }
    }
}
