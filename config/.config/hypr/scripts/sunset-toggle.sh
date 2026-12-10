#!/usr/bin/env bash
# Toggle manual del filtro de luz azul, para el módulo de waybar.
#
# hyprsunset NO expone consulta de estado por IPC (sólo temperature/identity/gamma),
# así que el estado lo guardamos nosotros. Vive en $XDG_RUNTIME_DIR a propósito:
# muere con la sesión, y al arrancar vuelve a mandar el horario de hyprsunset.conf
# en vez de lo que quedó pegado ayer a las 2am.
set -euo pipefail

STATE="${XDG_RUNTIME_DIR:-/tmp}/hyprsunset-manual"
NIGHT_TEMP=3400

case "${1:-status}" in
    toggle)
        if [[ -f $STATE ]]; then
            rm -f "$STATE"
            hyprctl hyprsunset identity >/dev/null
        else
            : > "$STATE"
            hyprctl hyprsunset temperature "$NIGHT_TEMP" >/dev/null
        fi
        # Refresca el módulo al toque en vez de esperar al próximo intervalo.
        pkill -RTMIN+7 waybar 2>/dev/null || true
        ;;
    status)
        if [[ -f $STATE ]]; then
            printf '{"text":"󰖔","class":"on","tooltip":"Filtro nocturno forzado (%sK) — clic para volver al horario"}\n' "$NIGHT_TEMP"
        else
            printf '{"text":"󰃠","class":"off","tooltip":"Filtro nocturno automático por horario (hyprsunset.conf)"}\n'
        fi
        ;;
    *)
        echo "uso: $(basename "$0") <toggle|status>" >&2
        exit 1
        ;;
esac
