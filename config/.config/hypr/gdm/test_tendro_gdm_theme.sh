#!/bin/bash
# Chequeo del tematizador del greeter con un gresource de mentira.
# Lo que se verifica es lo único que puede fallar en silencio: que al cambiar de
# tema los overrides NO se apilen (parche sobre parche) y que el update de
# gnome-shell refresque el respaldo en vez de revertir el CSS de upstream.
#
# Uso: ./test_tendro_gdm_theme.sh
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

unset TENDRO_GDM_HOME SUDO_USER   # los casos de tema van sin capa HUD
export TENDRO_GDM_SRC="$WORK/gnome-shell-theme.gresource"
export TENDRO_GDM_SHARE="$WORK/share"
mkdir -p "$TENDRO_GDM_SHARE/themes" "$WORK/src"

printf '/* tendro-greeter:alfa */\n#panel { color: #aaaaaa; }\n' > "$TENDRO_GDM_SHARE/themes/alfa.css"
printf '/* tendro-greeter:beta */\n#panel { color: #bbbbbb; }\n' > "$TENDRO_GDM_SHARE/themes/beta.css"

# gresource pristino v1
build_src() {
    local marker="$1" out="$WORK/build"
    rm -rf "$out"; mkdir -p "$out"
    for v in dark light high-contrast; do
        printf '/* upstream %s %s */\n' "$v" "$marker" > "$out/gnome-shell-$v.css"
    done
    {
        echo '<?xml version="1.0" encoding="UTF-8"?>'
        echo '<gresources><gresource prefix="/org/gnome/shell/theme">'
        for f in "$out"/*; do echo "<file>$(basename "$f")</file>"; done
        echo '</gresource></gresources>'
    } > "$out/t.xml"
    glib-compile-resources --sourcedir="$out" "$out/t.xml" --target="$TENDRO_GDM_SRC"
}

css_of() { gresource extract "$TENDRO_GDM_SRC" /org/gnome/shell/theme/gnome-shell-dark.css; }
count() { grep -c "$1" <<<"$(css_of)" || true; }

build_src v1
"$HERE/tendro-gdm-theme" alfa >/dev/null
[[ $(count 'tendro-greeter:alfa') == 1 ]] || { echo "FALLO: alfa no se aplicó"; exit 1; }

# Idempotencia: repetir el mismo tema no debe apendear de nuevo
"$HERE/tendro-gdm-theme" alfa >/dev/null
[[ $(count 'tendro-greeter:alfa') == 1 ]] || { echo "FALLO: alfa se apiló al repetir"; exit 1; }

# Cambio de tema: beta entra, alfa sale (parte del respaldo, no del parcheado)
"$HERE/tendro-gdm-theme" beta >/dev/null
[[ $(count 'tendro-greeter:beta') == 1 ]] || { echo "FALLO: beta no se aplicó"; exit 1; }
[[ $(count 'tendro-greeter:alfa') == 0 ]] || { echo "FALLO: alfa quedó apilado bajo beta"; exit 1; }

# Sin argumento: reusa el tema guardado en 'active'
"$HERE/tendro-gdm-theme" >/dev/null
[[ $(count 'tendro-greeter:beta') == 1 ]] || { echo "FALLO: no reusó el tema activo"; exit 1; }

# Update de gnome-shell: SRC pristino v2. El parche debe apoyarse en v2, no en v1.
build_src v2
"$HERE/tendro-gdm-theme" >/dev/null
grep -q 'upstream dark v2' <<<"$(css_of)" || { echo "FALLO: se revirtió al CSS viejo de upstream"; exit 1; }
[[ $(count 'tendro-greeter:beta') == 1 ]] || { echo "FALLO: beta no se reaplicó tras el update"; exit 1; }

# Tema sin CSS de greeter: no es error y no toca nada
before=$(css_of)
"$HERE/tendro-gdm-theme" kilroy >/dev/null
[[ "$before" == "$(css_of)" ]] || { echo "FALLO: un tema sin CSS modificó el gresource"; exit 1; }

# ── Capa HUD ─────────────────────────────────────────────────────────────────
# Usuario de mentira con forma hud y paleta del tema; generador y plantillas en SHARE.
FAKE="$WORK/home"; CFG="$FAKE/.config/hypr/settings"; mkdir -p "$CFG"
install -m755 "$HERE/tendro-gdm-hud.py" "$TENDRO_GDM_SHARE/tendro-gdm-hud.py"
mkdir -p "$TENDRO_GDM_SHARE/hud"; cp "$HERE"/hud/*.in "$TENDRO_GDM_SHARE/hud/"
printf '{"shape": "hud"}\n' > "$CFG/shell.json"
printf '{"source": "theme"}\n' > "$CFG/hud_palette.json"
theme_css() { printf '@define-color bg #0a1416;\n@define-color surface #102226;\n@define-color text #e6f2f0;\n@define-color text_muted #7e9a99;\n@define-color accent %s;\n@define-color accent2 #17c2a4;\n' "$1" > "$CFG/theme.css"; }
theme_css "#ff6b1a"
export TENDRO_GDM_HOME="$FAKE"
svg_of() { gresource extract "$TENDRO_GDM_SRC" /org/gnome/shell/theme/tendro-hud-frame.svg; }

"$HERE/tendro-gdm-theme" beta >/dev/null
[[ $(count 'tendro-greeter-hud:') == 1 ]] || { echo "FALLO: la capa hud no se aplicó"; exit 1; }
[[ $(count 'tendro-greeter:beta') == 1 ]] || { echo "FALLO: el tema se perdió con la capa hud"; exit 1; }
svg_of | grep -qi 'fill="#ff6b1a"' || { echo "FALLO: el marco no está en el gresource o no lleva el acento"; exit 1; }
! grep -qE '@[a-z_0-9]+@' <<<"$(css_of)$(svg_of)" || { echo "FALLO: quedaron marcadores sin reemplazar"; exit 1; }

"$HERE/tendro-gdm-theme" beta >/dev/null
[[ $(count 'tendro-greeter-hud:') == 1 ]] || { echo "FALLO: la capa hud se apiló al repetir"; exit 1; }

old_mark=$(grep -o 'tendro-greeter-hud:[0-9a-f]*' <<<"$(css_of)")
theme_css "#c6ff2e"
"$HERE/tendro-gdm-theme" beta >/dev/null
[[ $(count 'tendro-greeter-hud:') == 1 ]] || { echo "FALLO: paleta nueva apiló capas"; exit 1; }
[[ $(count "$old_mark") == 0 ]] || { echo "FALLO: la paleta nueva no reemplazó a la vieja"; exit 1; }
svg_of | grep -qi 'fill="#c6ff2e"' || { echo "FALLO: el marco no tomó el acento nuevo"; exit 1; }

# Hook de pacman: sin usuario, reusa la última capa generada
unset TENDRO_GDM_HOME
build_src v3
"$HERE/tendro-gdm-theme" >/dev/null
[[ $(count 'tendro-greeter-hud:') == 1 ]] || { echo "FALLO: el hook perdió la capa hud"; exit 1; }
grep -q 'upstream dark v3' <<<"$(css_of)" || { echo "FALLO: el hook no partió del upstream nuevo"; exit 1; }

# Vuelta a soft: la capa sale, el tema queda
export TENDRO_GDM_HOME="$FAKE"
printf '{"shape": "soft"}\n' > "$CFG/shell.json"
"$HERE/tendro-gdm-theme" beta >/dev/null
[[ $(count 'tendro-greeter-hud:') == 0 ]] || { echo "FALLO: la capa hud quedó en forma soft"; exit 1; }
[[ $(count 'tendro-greeter:beta') == 1 ]] || { echo "FALLO: el tema se perdió al quitar la capa"; exit 1; }

echo "OK"
