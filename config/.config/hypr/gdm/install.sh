#!/bin/bash
# Instala el tematizador del greeter de GDM y lo deja en el tema activo.
# Uso: sudo ~/.config/hypr/gdm/install.sh [tema]
#
# Reemplaza la instalación vieja `freeride-gdm-theme` (que sólo sabía de un
# tema) por `tendro-gdm-theme`, que toma el tema del escritorio. El respaldo
# pristino del gresource se conserva: se mueve, no se regenera.
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "corré con sudo" >&2; exit 1; }

USER_HOME=$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)
GDM_DIR="$USER_HOME/.config/hypr/gdm"
SHARE=/usr/local/share/tendro-gdm
OLD_SHARE=/usr/local/share/freeride-gdm

THEME="${1:-}"
[[ -n $THEME ]] || THEME=$(basename "$(readlink -f "$USER_HOME/.config/hypr/theme-active.lua")" .lua)

install -Dm755 "$GDM_DIR/tendro-gdm-theme" /usr/local/bin/tendro-gdm-theme
install -Dm644 "$GDM_DIR/95-tendro-gdm-theme.hook" /etc/pacman.d/hooks/95-tendro-gdm-theme.hook

install -d "$SHARE/themes"
for css in "$GDM_DIR"/themes/*.css; do
    install -Dm644 "$css" "$SHARE/themes/$(basename "$css")"
done

# Capa HUD (forma "hud" del escritorio): generador + plantillas, de root como el resto.
install -Dm755 "$GDM_DIR/tendro-gdm-hud.py" "$SHARE/tendro-gdm-hud.py"
install -d "$SHARE/hud"
for tpl in "$GDM_DIR"/hud/*.in; do
    install -Dm644 "$tpl" "$SHARE/hud/$(basename "$tpl")"
done

# Fuentes cyber para el greeter: gdm corre con su propio usuario y no ve
# ~/.local/share/fonts. Se copian (no symlink) a una carpeta del sistema.
FONT_SRC="$USER_HOME/.local/share/fonts/cyber"
if compgen -G "$FONT_SRC/*.ttf" >/dev/null; then
    install -d /usr/local/share/fonts/tendro-cyber
    install -m644 "$FONT_SRC"/*.ttf /usr/local/share/fonts/tendro-cyber/
    fc-cache -f /usr/local/share/fonts/tendro-cyber >/dev/null
fi

# El respaldo pristino es irreemplazable sin reinstalar gnome-shell: se mueve.
if [[ -f "$OLD_SHARE/gnome-shell-theme.gresource.orig" && ! -f "$SHARE/gnome-shell-theme.gresource.orig" ]]; then
    mv "$OLD_SHARE/gnome-shell-theme.gresource.orig" "$SHARE/gnome-shell-theme.gresource.orig"
fi

rm -f /usr/local/bin/freeride-gdm-theme /etc/pacman.d/hooks/95-freeride-gdm-theme.hook
rm -rf "$OLD_SHARE"

# El gresource instalado trae el parche viejo de freeride: se repone el pristino
# antes de tematizar, así el CSS nuevo no se apila sobre el anterior.
SRC=/usr/share/gnome-shell/gnome-shell-theme.gresource
if [[ -f "$SHARE/gnome-shell-theme.gresource.orig" ]] \
   && gresource extract "$SRC" /org/gnome/shell/theme/gnome-shell-dark.css 2>/dev/null \
      | grep -q "freeride-bold-greeter"; then
    install -Dm644 "$SHARE/gnome-shell-theme.gresource.orig" "$SRC"
fi

exec /usr/local/bin/tendro-gdm-theme "$THEME"
