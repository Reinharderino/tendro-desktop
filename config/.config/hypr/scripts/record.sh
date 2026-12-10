#!/usr/bin/env bash
# Grabación de pantalla con gpu-screen-recorder. Graba por NVENC (GPU) desde el
# driver 620; -fallback-cpu-encoding queda por si un driver futuro y FFmpeg
# vuelven a desfasarse en la API de NVENC (pasó con el 580: cae a x264 por CPU).
# Lo usan CTRL+SHIFT+Print, el menú de captura (tile Grabar) y el indicador de
# la barra (Session.qml), que se entera por `qs ipc call record started|stopped`.
#
# Uso: record.sh [area|screen]
#   Si ya hay una grabación en curso, la detiene (sea cual sea el argumento):
#   el mismo atajo empieza y termina.
#   area    (por defecto) región elegida con slurp
#   screen  monitor enfocado
# Guarda en ~/Vídeos/Grabaciones con el audio del sistema (sin micrófono).
set -euo pipefail

DIR="$(xdg-user-dir VIDEOS)/Grabaciones"
STATE="${XDG_RUNTIME_DIR:-/tmp}/record.pid"

# ── Detener ────────────────────────────────────────────────────────────────
if [[ -f $STATE ]] && read -r PID FILE < "$STATE" && kill -0 "$PID" 2>/dev/null; then
    kill -INT "$PID"                       # SIGINT: cierra el archivo bien
    while kill -0 "$PID" 2>/dev/null; do sleep 0.1; done
    rm -f "$STATE"
    qs ipc call record stopped >/dev/null 2>&1 || true   # indicador de la barra
    (
        choice=$(notify-send -a Grabación "Grabación guardada" "$(basename "$FILE")" \
                 -A open=Abrir -A folder=Carpeta 2>/dev/null || true)
        case "$choice" in
            open)   xdg-open "$FILE" ;;
            folder) xdg-open "$DIR" ;;
        esac
    ) >/dev/null 2>&1 &
    disown
    exit 0
fi

# ── Empezar ────────────────────────────────────────────────────────────────
mkdir -p "$DIR"
FILE="$DIR/grabacion_$(date +%F_%H-%M-%S).mp4"
sleep 0.2   # que el menú que lanzó esto se vaya antes

case "${1:-area}" in
    area)
        # slurp da "X,Y WxH"; gsr quiere "WxH+X+Y". Esc = cancelado, sin aviso.
        G=$(slurp) || exit 0
        read -r XY WH <<< "$G"
        TARGET=(-w region -region "${WH}+${XY/,/+}") ;;
    screen)
        MON=$(hyprctl monitors -j | python3 -c 'import json,sys; print(next(m["name"] for m in json.load(sys.stdin) if m["focused"]))')
        TARGET=(-w "$MON") ;;
    *) echo "uso: $(basename "$0") [area|screen]" >&2; exit 1 ;;
esac

gpu-screen-recorder "${TARGET[@]}" -f 60 -a default_output -ac aac -fallback-cpu-encoding yes -o "$FILE" >/dev/null 2>&1 &
PID=$!
sleep 0.5
if ! kill -0 "$PID" 2>/dev/null; then
    notify-send -a Grabación -u critical "No se pudo grabar" "gpu-screen-recorder terminó al arrancar"
    exit 1
fi
echo "$PID $FILE" > "$STATE"
qs ipc call record started >/dev/null 2>&1 || true   # punto rojo + tiempo en la barra
notify-send -a Grabación -u low "Grabando" "CTRL+SHIFT+Print (o Grabar en el menú) para detener"
