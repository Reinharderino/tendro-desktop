#!/usr/bin/env bash
# Capturas del escritorio para el README: abre cada panel de Quickshell, espera la
# animación, saca la captura del monitor y lo cierra. Deja fuera el panel Inicio
# (SUPER+D, carpetas personales) y el portapapeles.
# Uso: tools/screenshots.sh [monitor]   (por defecto DP-2)
set -euo pipefail
OUT="$(cd "$(dirname "$0")/.." && pwd)/assets/screenshots"
MON="${1:-DP-2}"
WAIT="${WAIT:-1.4}"
mkdir -p "$OUT"
command -v grim >/dev/null || { echo "falta grim"; exit 1; }

shot() { sleep "$WAIT"; grim -o "$MON" "$OUT/$1.png"; echo "  ✓ $1.png"; }
panel() { # nombre  abrir...  -- cerrar...
    local name=$1; shift; local open=() close=()
    while [ $# -gt 0 ] && [ "$1" != "--" ]; do open+=("$1"); shift; done; shift
    close=("$@")
    qs ipc call "${open[@]}"; shot "$name"; qs ipc call "${close[@]}"; sleep 0.6
}

echo "Capturas en $OUT (monitor $MON). No toques el teclado unos segundos..."
sleep 2
shot 01-escritorio
panel 02-dashboard      dashboard toggle    -- dashboard close
panel 03-bluetooth      dashboard bluetooth -- dashboard close
panel 04-mezclador      dashboard mixer     -- dashboard close
panel 05-clima          dashboard weather   -- dashboard close
panel 06-lanzador       launcher toggle     -- launcher close
panel 07-atajos         keys open           -- keys close
panel 08-captura        capture toggle      -- capture close
panel 09-wallpapers     wallpaper showOnly andes -- wallpaper close
panel 10-sesion         session toggle      -- session close
echo "Listo. Revisa las capturas antes de subirlas (notificaciones, nombres de equipos)."
