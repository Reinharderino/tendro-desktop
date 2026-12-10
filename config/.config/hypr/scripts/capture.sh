#!/usr/bin/env bash
# Captura de pantalla con aviso. La usan los binds de Print y el menú de
# Quickshell (CaptureMenu.qml, SUPER+SHIFT+S).
#
# Uso: capture.sh <area|window|screen> [save|edit]
#        capture.sh text
#   area    región elegida con slurp
#   window  ventana enfocada
#   screen  monitor enfocado
#   save    (por defecto) guarda en ~/Imágenes/Capturas y copia al portapapeles
#   edit    abre satty para anotar; satty guarda en la misma carpeta
#   text    OCR: región con slurp -> tesseract -> portapapeles. No guarda imagen.
#           Usa spa+eng si están instalados (tesseract-data-spa/eng); si no, `lat`
#           (idioma latín: lee, pero confunde símbolos). Captura a escala 2:
#           el texto chico de pantalla se reconoce mucho mejor ampliado.
#
# La notificación trae la miniatura y dos acciones: Abrir y Carpeta.
set -euo pipefail

MODE="${1:-area}"
ACTION="${2:-save}"
DIR="$HOME/Imágenes/Capturas"
FILE="$DIR/captura_$(date +%F_%H-%M-%S).png"
mkdir -p "$DIR"

# El menú que lanzó esto tiene que haberse ido antes del disparo.
sleep 0.2

if [[ $MODE == text ]]; then
    GEOM=$(slurp) || exit 0
    LANGS=$(tesseract --list-langs 2>/dev/null | grep -xE 'spa|eng' | paste -sd+)
    TEXT=$(grim -s 2 -g "$GEOM" - | tesseract stdin stdout -l "${LANGS:-lat}" 2>/dev/null | sed -e 's/[[:space:]]*$//' -e '/./,$!d')
    if [[ -z ${TEXT//[[:space:]]/} ]]; then
        notify-send -a Capturas -u low "Texto" "No se encontró texto en la región"
        exit 0
    fi
    printf '%s' "$TEXT" | wl-copy
    # El cuerpo admite markup: escapar para que un "<" leído no rompa el aviso.
    notify-send -a Capturas "Texto copiado" \
        "$(printf '%s' "$TEXT" | head -c 160 | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')"
    exit 0
fi

case "$MODE" in
    area)
        # Esc en slurp = cancelado: no es error, no hay aviso.
        GEOM=$(slurp) || exit 0 ;;
    window)
        GEOM=$(hyprctl activewindow -j | python3 -c '
import json, sys
w = json.load(sys.stdin)
if not w.get("size"): sys.exit(1)
print("%d,%d %dx%d" % (*w["at"], *w["size"]))') \
            || { notify-send -a Capturas "Captura" "No hay ventana enfocada"; exit 1; } ;;
    screen)
        MON=$(hyprctl monitors -j | python3 -c 'import json,sys; print(next(m["name"] for m in json.load(sys.stdin) if m["focused"]))') ;;
    *) echo "uso: $(basename "$0") <area|window|screen> [save|edit] | text" >&2; exit 1 ;;
esac

shoot() {   # $1 = destino ("-" para stdout)
    if [[ $MODE == screen ]]; then grim -o "$MON" "$1"; else grim -g "$GEOM" "$1"; fi
}

if [[ $ACTION == edit ]]; then
    shoot - | satty --filename - --output-filename "$FILE"
    exit 0
fi

shoot "$FILE"
wl-copy < "$FILE"

# Acción en segundo plano: notify-send -A espera la respuesta, y el script
# (que corre desde un bind) no debe quedar colgado de ella.
(
    choice=$(notify-send -a Capturas -i "$FILE" "Captura guardada y copiada" "$(basename "$FILE")" \
             -A open=Abrir -A folder=Carpeta 2>/dev/null || true)
    case "$choice" in
        open)   xdg-open "$FILE" ;;
        folder) xdg-open "$DIR" ;;
    esac
) >/dev/null 2>&1 &
disown
