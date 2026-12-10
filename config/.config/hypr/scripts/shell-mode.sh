#!/usr/bin/env bash
# Alterna el shell de escritorio entre Quickshell y lo anterior, EN VIVO.
#
# Uso: shell-mode.sh <quickshell|legacy|toggle|status>
#      shell-mode.sh bar [waybar|quickshell]
#      shell-mode.sh shape [classic|soft|hud]
#      shell-mode.sh color [theme|dynamic]
#
#   quickshell  OSD + notificaciones + dashboard propios (~/.config/quickshell)
#   legacy      swayosd + swaync + waybar (lo de antes de 2026-11-15)
#   bar ...     qué barra usa el modo quickshell. Switch aparte porque la barra de
#               Quickshell se arma por fases; en legacy la barra es siempre waybar.
#               Sin argumento, muestra la actual.
#   shape ...   forma de Quickshell: classic (la de cada tema) o soft (bordes
#               redondeados, vidrio con blur, sombra difusa; capa _soft de
#               quickshell/shapes.json). hud: claro, recto, bisel 45° en los marcos,
#               sombra suave, barras segmentadas (capa _hud). Quickshell la toma en vivo.
#   color ...   paleta de Quickshell y del borde activo: theme (la del tema) o
#               dynamic (sacada del wallpaper por wallpaper-palette.py; se
#               regenera sola al cambiar de wallpaper). Terminal, GTK y Qt
#               siguen en el tema.
#
# Escribe settings/shell.json (lo lee hyprland.lua al arrancar y en cada reload, y
# Quickshell en vivo) y hace el cambio sin cerrar sesión: el dueño de
# org.freedesktop.Notifications tiene que ser UNO solo, por eso swaync se enmascara
# en modo quickshell (su .service de D-Bus lo levantaría con la primera
# notificación y le ganaría a qs).
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "shell-mode.sh va como el usuario del escritorio (usa systemctl --user)." >&2
    exit 1
fi

CFG="$HOME/.config/hypr/settings/shell.json"

# get <clave> <default> / set_key <clave> <valor>. shell.json guarda varias claves
# (mode, bar): se edita como JSON, nunca se reescribe entero con una sola.
get() {
    python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2], sys.argv[3]))' \
        "$CFG" "$1" "$2" 2>/dev/null || echo "$2"
}
set_key() {
    python3 -c '
import json, sys
path, key, val = sys.argv[1:]
try:
    d = json.load(open(path))
except (OSError, ValueError):
    d = {}
d[key] = val
open(path, "w").write(json.dumps(d, indent=2) + "\n")
' "$CFG" "$1" "$2"
}
current() { get mode quickshell; }

# El greeter de GDM lleva la capa HUD según la forma (y la paleta, con color dynamic):
# se re-tematiza sin argumento (reusa el tema activo). Sin la regla sudoers, se avisa.
gdm_refresh() {
    local t=/usr/local/bin/tendro-gdm-theme
    [[ -x $t ]] || return 0
    sudo -n "$t" >/dev/null 2>&1 || echo "  greeter de GDM: corré  sudo $t" >&2
}

# La barra de Quickshell (Bar.qml) se dibuja sola al leer shell.json; acá sólo se
# apaga o levanta waybar para que nunca haya dos barras reservando espacio.
apply_bar() {
    if [[ $(current) == quickshell && $(get bar waybar) == quickshell ]]; then
        pkill -x waybar 2>/dev/null || true
    else
        pgrep -x waybar >/dev/null || setsid -f waybar >/dev/null 2>&1
    fi
}

if [[ ${1:-} == bar ]]; then
    case "${2:-}" in
        waybar|quickshell)
            set_key bar "$2"
            apply_bar
            hyprctl reload >/dev/null   # SUPER+SHIFT+W reinicia la barra que corresponda
            echo "barra: $2"
            ;;
        "") get bar waybar ;;
        *) echo "uso: $(basename "$0") bar [waybar|quickshell]" >&2; exit 1 ;;
    esac
    exit 0
fi

if [[ ${1:-} == shape ]]; then
    case "${2:-}" in
        # reload: el blur global se prende en modo suave (hyprland.lua, después del tema)
        classic|soft|hud) set_key shape "$2"; hyprctl reload >/dev/null; gdm_refresh; echo "forma: $2" ;;
        "") get shape classic ;;
        *) echo "uso: $(basename "$0") shape [classic|soft|hud]" >&2; exit 1 ;;
    esac
    exit 0
fi

if [[ ${1:-} == color ]]; then
    case "${2:-}" in
        # dynamic: paleta del wallpaper primero; si falla (set -e) no se cambia nada.
        dynamic) "$(dirname "$0")/wallpaper-palette.py" >/dev/null
                 set_key color dynamic; hyprctl reload >/dev/null; echo "color: dynamic" ;;
        theme)   set_key color theme; hyprctl reload >/dev/null; echo "color: theme" ;;
        "") get color theme ;;
        *) echo "uso: $(basename "$0") color [theme|dynamic]" >&2; exit 1 ;;
    esac
    exit 0
fi

MODE="${1:-status}"
case "$MODE" in
    status) echo "$(current) (barra: $(get bar waybar), forma: $(get shape classic))"; exit 0 ;;
    toggle) [[ $(current) == legacy ]] && MODE=quickshell || MODE=legacy ;;
    quickshell|legacy) ;;
    *) echo "uso: $(basename "$0") <quickshell|legacy|toggle|status> | bar [waybar|quickshell]" >&2; exit 1 ;;
esac

set_key mode "$MODE"

if [[ $MODE == quickshell ]]; then
    systemctl --user stop swaync 2>/dev/null || true
    systemctl --user mask swaync >/dev/null
    pkill -x swayosd-server 2>/dev/null || true
    systemctl --user start quickshell   # Restart=on-failure: revive si se cae
else
    systemctl --user stop quickshell
    systemctl --user unmask swaync >/dev/null
    systemctl --user start swaync
    pgrep -x swayosd-server >/dev/null || setsid -f swayosd-server >/dev/null 2>&1
fi
apply_bar

# Los binds (SUPER+N, SUPER+SHIFT+W, XF86Audio*) se eligen al evaluar hyprland.lua.
hyprctl reload >/dev/null
notify-send -a "Shell" "Modo $MODE" "OSD, notificaciones, barra y SUPER+N cambiados" 2>/dev/null || true
echo "$MODE"
