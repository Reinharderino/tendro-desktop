#!/usr/bin/env bash
# Prueba un hyprland.lua candidato y vuelve al actual SOLO si los atajos no cargan.
# Uso: probar-config.sh [candidato]   (por defecto ~/.config/hypr/hyprland.lua.nuevo)
set -u
H="$HOME/.config/hypr"
CAND="${1:-$H/hyprland.lua.nuevo}"
[[ -f $CAND ]] || { echo "no existe $CAND" >&2; exit 1; }

if ! cp -p "$H/hyprland.lua" "$H/hyprland.lua.antes-de-probar"; then
    echo "ERROR: no se pudo respaldar hyprland.lua; no se cambió nada." >&2
    exit 1
fi
# La copia se VERIFICA: antes un cp fallido igual terminaba en "OK" (contaba los
# atajos de la config vieja). Si no quedó idéntico al candidato, no se sigue.
if ! cp "$CAND" "$H/hyprland.lua" || ! cmp -s "$CAND" "$H/hyprland.lua"; then
    echo "ERROR: no se pudo escribir $H/hyprland.lua; sigue activa la config anterior." >&2
    ls -l "$H/hyprland.lua" >&2
    command -v lsattr >/dev/null && lsattr "$H/hyprland.lua" >&2 2>/dev/null
    exit 1
fi
hyprctl reload >/dev/null
sleep 2

n=$(hyprctl binds 2>/dev/null | grep -c "modmask")
echo "atajos cargados: $n"
errs=$(hyprctl configerrors 2>/dev/null)

if (( n < 20 )); then
    cp -p "$H/hyprland.lua.antes-de-probar" "$H/hyprland.lua"
    hyprctl reload >/dev/null
    echo "ROTO: revertido a la versión anterior. Errores:"
    echo "$errs"
    exit 1
fi
echo "OK: la versión nueva quedó activa."
[[ -n ${errs// /} ]] && { echo "Avisos de config (no rompen nada):"; echo "$errs"; }
echo "Para volver atrás: cp $H/hyprland.lua.antes-de-probar $H/hyprland.lua && hyprctl reload"
