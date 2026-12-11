#!/usr/bin/env bash
# Primer arranque de Tendro: lo que el instalador no puede hacer fuera de la sesión.
# hyprpm necesita Hyprland corriendo (compila los plugins contra esa versión), así
# que install.sh deja ~/.local/state/tendro-desktop/firstrun y hyprland.lua abre
# este script en una terminal al entrar. También sirve a mano, cuando quieras:
#   ~/.config/hypr/scripts/tendro-firstrun.sh
set -uo pipefail
STATE="$HOME/.local/state/tendro-desktop"
MARK="$STATE/firstrun"
REPO="" THEME=""
# shellcheck disable=SC1090
[[ -f $MARK ]] && source "$MARK"      # REPO=… THEME=… (los deja install.sh)
# Sin marca (corrido a mano): busca el repo y NO cambia el tema que tengas.
if [[ -z $REPO || ! -d $REPO ]]; then
    for d in "${TENDRO_DESKTOP_DIR:-}" "$HOME/.local/share/tendro/tendro-desktop" "$HOME/Proyectos/tendro-desktop"; do
        [[ -n $d && -f $d/packages/hyprpm.txt ]] && { REPO=$d; break; }
    done
fi
LIST="$REPO/packages/hyprpm.txt"
fail=0

say()  { printf '\n\033[1;33m» %s\033[0m\n' "$*"; }
warn() { printf '\033[1;31m  ! %s\033[0m\n' "$*"; fail=1; }

if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    echo "Esto se corre dentro de la sesión de Hyprland."; exit 1
fi

say "Plugins de Hyprland (hyprpm). Puede pedir tu contraseña de sudo y tardar unos minutos."
if command -v hyprpm >/dev/null && [[ -f $LIST ]]; then
    hyprpm update || warn "hyprpm update falló"
    while IFS= read -r line; do
        read -r url plugins <<<"$line"
        yes | hyprpm add "$url" >/dev/null 2>&1 || true   # ya agregado = error inofensivo
        for p in $plugins; do hyprpm enable "$p" || warn "no se pudo habilitar $p"; done
    done < <(grep -vE '^\s*(#|$)' "$LIST")
    hyprpm reload -n || warn "hyprpm reload falló"
else
    warn "falta hyprpm o la lista $LIST"
fi

say "hyprmosaic (efectos de abrir/cerrar ventanas)"
SO="$HOME/.config/hypr/plugins/hyprmosaic/hyprmosaic.so"
[[ -f $SO ]] || bash "$HOME/.config/hypr/scripts/install-extras.sh" hyprmosaic || warn "no compiló hyprmosaic"
if [[ -f $SO ]] && ! hyprctl plugins list | grep -q hyprmosaic; then
    hyprctl plugin load "$SO" >/dev/null || warn "no cargó hyprmosaic"
fi

if [[ -n $THEME ]]; then
    say "Tema: $THEME"
    "$HOME/.config/hypr/scripts/theme.sh" "$THEME" || warn "theme.sh falló"
fi
hyprctl reload >/dev/null

if (( fail == 0 )); then
    rm -f "$MARK"
    notify-send -a Tendro "Tendro listo" "Plugins y tema instalados. SUPER+F1 muestra los atajos." 2>/dev/null
    say "Listo. Puedes cerrar esta ventana."
else
    notify-send -a Tendro -u critical "Tendro: algo falló" "Revisa la terminal; se reintenta en el próximo inicio." 2>/dev/null
    say "Hubo errores (arriba). Se vuelve a intentar en el próximo inicio de sesión."
fi
read -rp "Enter para cerrar…" _ || true
exit "$fail"
