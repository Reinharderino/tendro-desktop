#!/usr/bin/env bash
# Cambia el tema del escritorio: mueve los symlinks por tema y reparte la paleta.
#
# Uso: theme.sh <freeride|valle-nevado|kilroy|parkrat|whiteout|goretex-94|sub-bass>
#
# Spec: ~/.config/hypr/docs/superpowers/specs/2026-07-26-valle-nevado-rice-design.md
set -euo pipefail

# Correr con sudo rompe el tema de las apps sin fallar: `gsettings` escribe en el
# dconf de root y todo lo que se genere queda root:root en $HOME, así que el
# siguiente cambio de tema como usuario no puede pisarlo.
if [[ $EUID -eq 0 ]]; then
    echo "theme.sh no va con sudo: gsettings iría al dconf de root y los archivos" >&2
    echo "generados quedarían root:root. Corrélo como el usuario del escritorio." >&2
    exit 1
fi

THEME="${1:-}"
# TendroSettings: ruta y Python los resuelve ajustes-env.sh (portable).
source "$(dirname "$(readlink -f "$0")")/ajustes-env.sh"

# El nombre del tema del ESCRITORIO no siempre coincide con el de TendroSettings:
# hoy coinciden: `freeride` del escritorio ES la paleta clara de la web
# (bg #f2f4f5, tinta #111, pistacho #7a9e4b). El mapeo a `gotico` que había acá
# era un parche de cuando el escritorio usaba la variante oscura frosted.
case "$THEME" in
    freeride)     DS_THEME="freeride";     STARSHIP_PALETTE="freeride_bold"
                  TERM_FONT="BlexMono Nerd Font Mono" ;;
    valle-nevado) DS_THEME="valle-nevado"; STARSHIP_PALETTE="valle_nevado"
                  TERM_FONT="JetBrainsMono Nerd Font Mono" ;;
    # Kilroy usa la misma mono que freeride (BlexMono es la única Nerd Font mono
    # instalada).
    kilroy)       DS_THEME="kilroy";       STARSHIP_PALETTE="kilroy_hazard"
                  TERM_FONT="BlexMono Nerd Font Mono" ;;
    # Park Rat es el único con terminal translúcido: su superficie ya es
    # translúcida en waybar/wofi y la sombra es un glow difuso, no un bloque
    # sólido que se pueda traslucir sucio. La opacidad la pone su window_rule
    # en themes/parkrat.lua, no acá.
    parkrat)      DS_THEME="parkrat";      STARSHIP_PALETTE="parkrat_neon"
                  TERM_FONT="BlexMono Nerd Font Mono" ;;

    # Whiteout es el único con el terminal INVERTIDO: el escritorio es blanco y
    # la superficie del terminal es #14171a. La inversión vive entera en
    # alacritty/themes/whiteout.toml y en el .colorscheme de konsole; acá no hay
    # nada especial que hacer, sólo apuntar a los archivos correctos.
    whiteout)     DS_THEME="whiteout";     STARSHIP_PALETTE="whiteout"
                  TERM_FONT="BlexMono Nerd Font Mono" ;;

    # Gore-Tex 94: el único con radio 9 y con radio DIFERENCIAL (los flotantes
    # suben a 14 por window_rule en themes/goretex-94.lua). La opacidad 0.93/0.82
    # también la pone el tema, no acá.
    goretex-94)   DS_THEME="goretex-94";   STARSHIP_PALETTE="goretex_94"
                  TERM_FONT="JetBrainsMono Nerd Font Mono" ;;

    # Sub-Bass: el más caro en GPU (blur 6/2 + sombra range 24). Si con muchas
    # ventanas se nota, la palanca es el bloque `blur` de themes/sub-bass.lua.
    sub-bass)     DS_THEME="sub-bass";     STARSHIP_PALETTE="sub_bass"
                  TERM_FONT="BlexMono Nerd Font Mono" ;;
    *)
        echo "uso: $(basename "$0") <freeride|valle-nevado|kilroy|parkrat|whiteout|goretex-94|sub-bass>" >&2
        exit 1
        ;;
esac

# ── Symlinks por tema: "enlace|destino" ─────────────────────────────────────
# El destino es relativo al directorio del enlace, así el symlink no se rompe si
# se mueve $HOME. La plantilla %T se reemplaza por el nombre del tema.
# Con "?" adelante el enlace es OPCIONAL: si falta el destino se salta en vez de
# abortar. Es para las apps que todavía no tienen los cuatro temas escritos
# (anyrun hoy) — sin esto, un tema incompleto bloquea el cambio entero.
LINKS=(
    "?$HOME/.config/anyrun/style.css|themes/%T/style.css"
    "$HOME/.config/hypr/theme-active.lua|themes/%T.lua"
    "$HOME/.config/hypr/hyprlock.conf|themes/hyprlock/%T.conf"
    "$HOME/.config/waybar/style.css|themes/%T/style.css"
    "$HOME/.config/waybar/theme-active.jsonc|themes/%T/bar.jsonc"
    "$HOME/.config/wofi/style.css|themes/%T/style.css"
    "$HOME/.config/swaync/style.css|themes/%T/style.css"
    "$HOME/.config/alacritty/theme-active.toml|themes/%T.toml"
    "$HOME/.local/share/konsole/TendroActive.colorscheme|themes/%T.colorscheme"
)

# ── Validar TODO antes de mover nada ────────────────────────────────────────
# Un nombre válido pero con archivos faltantes no debe dejar symlinks a medio
# mover: el escritorio quedaría mitad un tema y mitad el otro.
declare -a MISSING=()
for entry in "${LINKS[@]}"; do
    [[ ${entry:0:1} == "?" ]] && continue
    link="${entry%%|*}"
    target="${entry##*|}"
    target="${target//%T/$THEME}"
    [[ -e "$(dirname "$link")/$target" ]] || MISSING+=("$(dirname "$link")/$target")
done

if (( ${#MISSING[@]} > 0 )); then
    echo "faltan archivos del tema '$THEME', no se movió nada:" >&2
    printf '  %s\n' "${MISSING[@]}" >&2
    exit 1
fi

for entry in "${LINKS[@]}"; do
    optional=""
    [[ ${entry:0:1} == "?" ]] && { optional=1; entry="${entry:1}"; }
    link="${entry%%|*}"
    target="${entry##*|}"
    target="${target//%T/$THEME}"
    if [[ -n $optional && ! -e "$(dirname "$link")/$target" ]]; then
        echo "aviso: $THEME no tiene tema para $(basename "$(dirname "$link")"), se deja el anterior" >&2
        continue
    fi
    ln -sfn "$target" "$link"
done

# ── Repartir la paleta ──────────────────────────────────────────────────────
# apply_theme escribe appearance.json, app_colors.json, kdeglobals, gsettings y
# theme.css, hace `hyprctl reload` y le manda SIGUSR2 a waybar.
if [[ -n "$AJUSTES" && -n "$AJUSTES_PY" ]]; then
    ( cd "$AJUSTES" && "$AJUSTES_PY" -m ajustes.core.themes apply "$DS_THEME" )
else
    echo "aviso: TendroSettings no encontrado; sólo se movieron los symlinks" >&2
    hyprctl reload >/dev/null
    killall -SIGUSR2 waybar 2>/dev/null || true
fi

# ── Wallpaper por tema ──────────────────────────────────────────────────────
# Convención: ~/Imágenes/<tema>/<tema>-<ancho>x<alto>.png. La resolución se toma
# del path que YA tiene cada monitor en wallpaper.json, así no hace falta
# consultar a Hyprland ni mantener una tabla de monitores acá.
# Si un tema no trae wallpapers (freeride, valle-nevado hoy), no se toca nada:
# el escritorio se queda con el que estaba, que es mejor que dejarlo en negro.
python3 - "$THEME" <<'PY' || echo "aviso: no se pudo cambiar el wallpaper" >&2
import json, re, subprocess, sys
from pathlib import Path

theme = sys.argv[1]
home = Path.home()
cfg = home / ".config/hypr/settings/wallpaper.json"
data = json.loads(cfg.read_text())
monitors = data.get("monitors", {})

changed = {}
for mon, entry in monitors.items():
    size = re.search(r"(\d+x\d+)", Path(entry["path"]).name)
    if not size:
        continue
    cand = home / "Imágenes" / theme / f"{theme}-{size.group(1)}.png"
    if cand.exists():
        entry["path"] = str(cand)
        changed[mon] = str(cand)

if not changed:
    sys.exit(0)

cfg.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")

# hyprpaper.conf lo genera hypr-ajustes, pero si no se actualiza acá el
# escritorio vuelve al wallpaper anterior en el próximo arranque.
hp = home / ".config/hypr/hyprpaper.conf"
if hp.exists():
    text = hp.read_text()
    for mon, path in changed.items():
        text = re.sub(
            rf"(monitor\s*=\s*{re.escape(mon)}\s*\n\s*path\s*=\s*)[^\n]+",
            lambda m: m.group(1) + path, text,
        )
    hp.write_text(text)

for mon, path in changed.items():
    subprocess.run(["hyprctl", "hyprpaper", "wallpaper", f"{mon},{path}"],
                   capture_output=True)
PY

# ── Color dinámico ──────────────────────────────────────────────────────────
# Con shell.json color: dynamic, la paleta del wallpaper toma claro/oscuro del
# tema activo: un tema nuevo con el mismo wallpaper también la invalida. Quickshell
# repinta solo al ver dynamic.json; el reload le pasa el borde a Hyprland.
if [[ $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("color",""))' \
        "$HOME/.config/hypr/settings/shell.json" 2>/dev/null) == dynamic ]]; then
    "$HOME/.config/hypr/scripts/wallpaper-palette.py" >/dev/null && hyprctl reload >/dev/null \
        || echo "aviso: no se pudo regenerar la paleta dinámica" >&2
fi


# ── GTK y Qt (qt6ct) ────────────────────────────────────────────────────────
# El apply de TendroSettings sólo escribe kdeglobals y `gsettings color-scheme`.
# Eso no alcanza en esta máquina:
#   · GTK2/3 con XDG_CURRENT_DESKTOP=Hyprland leen settings.ini, no gsettings, y
#     ahí el nombre del tema estaba fijo en Adwaita-dark para todos los temas.
#   · Las apps Qt van por qt6ct (hyprland.lua), que lee su propio archivo de
#     paleta e IGNORA kdeglobals.
# Los dos se derivan de settings/themes.json, que ya es la fuente de la paleta.
python3 - "$THEME" <<'PY' || echo "aviso: no se pudo sincronizar GTK/qt6ct" >&2
import json, sys
from pathlib import Path

theme = sys.argv[1]
home = Path.home()
pal = json.loads((home / ".config/hypr/settings/themes.json").read_text())
pal = pal.get("themes", {}).get(theme)
if not pal:
    print(f"aviso: '{theme}' no está en themes.json; GTK y qt6ct sin tocar", file=sys.stderr)
    sys.exit(0)


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lum(h):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


bg, surface = pal["bg"], pal["surface"]
text, muted, accent = pal["text"], pal["text_muted"], pal["accent"]
dark = lum(bg) < 0.35

# ── GTK 2/3/4 ───────────────────────────────────────────────────────────────
# Sólo se reemplazan claves que YA existen: estos archivos los escribe nwg-look
# y tienen fuentes, cursor y hinting que no son nuestros.
subs = {
    # adw-gtk3 (paquete adw-gtk-theme) es Adwaita para GTK3 que lee los colores
    # con nombre de ~/.config/gtk-3.0/gtk.css; sin él, GTK3 queda en gris.
    "gtk-theme-name": (("adw-gtk3-dark" if dark else "adw-gtk3")
                       if Path("/usr/share/themes/adw-gtk3").is_dir()
                       else ("Adwaita-dark" if dark else "Adwaita")),
    "gtk-icon-theme-name": "Papirus-Dark" if dark else "Papirus",
    "gtk-application-prefer-dark-theme": "1" if dark else "0",
}
for rel, quoted in ((".config/gtk-3.0/settings.ini", False),
                    (".config/gtk-4.0/settings.ini", False),
                    (".gtkrc-2.0", True)):
    path = home / rel
    if not path.exists():
        continue
    out = []
    for line in path.read_text().splitlines():
        key = line.split("=", 1)[0].strip()
        if key in subs:
            val = subs[key]
            # gtkrc-2.0 cita los strings; el prefer-dark no existe en GTK2 y no
            # se agrega, por eso sólo se pisan claves presentes.
            out.append(f'{key}="{val}"' if quoted and not val.isdigit() else f"{key}={val}")
        else:
            out.append(line)
    path.write_text("\n".join(out) + "\n")

# ── qt6ct ───────────────────────────────────────────────────────────────────
# La paleta la escribe qt-palette.py, llamado desde yazi-theme.sh (más abajo),
# para que también siga al color dinámico. Acá sólo se apunta qt6ct a ella.
qt6 = home / ".config/qt6ct/colors/hyprajustes.conf"

# El icon_theme de qt6ct es independiente del de GTK y también sigue al tema.
conf = home / ".config/qt6ct/qt6ct.conf"
if conf.exists():
    lines = []
    for line in conf.read_text().splitlines():
        if line.startswith("icon_theme="):
            line = "icon_theme=" + subs["gtk-icon-theme-name"]
        elif line.startswith("color_scheme_path="):
            line = f"color_scheme_path={qt6}"
        elif line.startswith("custom_palette="):
            line = "custom_palette=true"
        lines.append(line)
    conf.write_text("\n".join(lines) + "\n")

print(f"  GTK: {subs['gtk-theme-name']} · iconos {subs['gtk-icon-theme-name']}")
PY

# starship no soporta include ni symlink de paleta: se muta la única línea que
# cambia. Las dos paletas viven en el mismo archivo, que referencia sólo nombres
# semánticos (color_accent, color_aqua…), así que no hay nada más que tocar.
STARSHIP_CONF="$HOME/.config/starship.toml"
if [[ -f "$STARSHIP_CONF" ]]; then
    sed -i "s/^palette = .*/palette = '$STARSHIP_PALETTE'/" "$STARSHIP_CONF"
fi

# ── Yazi, Fresh, starship, Alacritty, Qt y GTK4 (yazi-theme.sh) ───────────────
# Después de la línea de starship: con color dinámico, yazi-theme.sh la vuelve a
# poner en 'dynamic'. En modo tema regenera todo con los colores del tema.
"$HOME/.config/hypr/scripts/yazi-theme.sh" >/dev/null || echo "aviso: no se pudo generar el tema de Yazi" >&2

# La fuente del terminal vive en alacritty.toml, no en el archivo del tema:
# fastfetch parsea ese archivo y NO sigue el `import`, así que con [font] adentro
# del tema reportaba "monospace (11.25pt)" en vez de la fuente real. Se muta acá.
#
# La opacidad YA NO se toca acá. Alacritty la aplicaba sobre la que ya pone
# Hyprland y las dos se multiplican: 0.94 (toml) x 0.94 (parkrat) = 0.884 real,
# un valor que nadie eligió. Ahora alacritty.toml queda fijo en 1.0 y la única
# palanca es Hyprland — el tema activo decide, y cambia con él sin desincronizarse.
ALACRITTY_CONF="$HOME/.config/alacritty/alacritty.toml"
if [[ -f "$ALACRITTY_CONF" ]]; then
    sed -i -e "s/family = \"[^\"]*\"/family = \"$TERM_FONT\"/g" "$ALACRITTY_CONF"
fi

# Konsole no tiene import: la fuente va en el perfil, con su formato de 10 campos.
KONSOLE_PROFILE="$HOME/.local/share/konsole/Garuda.profile"
if [[ -f "$KONSOLE_PROFILE" ]]; then
    sed -i "s/^Font=.*/Font=$TERM_FONT,11,-1,5,50,0,0,0,0,0/" "$KONSOLE_PROFILE"
fi

# La misma fuente es el "monospace" del sistema, así el código se ve igual en la
# terminal, en GTK y en Qt: fontconfig (apps que piden la genérica), gsettings
# (GTK/libadwaita) y la fuente fija de qt6ct (Kate, Okular...). Antes eran
# IosevkaTerm, Liberation Mono y Adwaita Sans (ni siquiera monoespaciada).
FC_CONF="$HOME/.config/fontconfig/fonts.conf"
[[ -f $FC_CONF ]] && sed -i "/<string>monospace<\/string>/,/<\/edit>/ s|<edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>[^<]*</string>|<edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>$TERM_FONT</string>|" "$FC_CONF"
gsettings set org.gnome.desktop.interface monospace-font-name "$TERM_FONT 11" 2>/dev/null || true
QT6CT_CONF="$HOME/.config/qt6ct/qt6ct.conf"
[[ -f $QT6CT_CONF ]] && sed -i "s|^fixed=.*|fixed=\"$TERM_FONT,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular,0,0\"|" "$QT6CT_CONF"

# Alacritty vigila por inotify la ruta RESUELTA del import. Al mover el symlink a
# otro archivo el watcher sigue apuntando al anterior y la ventana abierta no
# cambia nunca. Tocar el config principal, que también está vigilado, fuerza el
# reload completo y la re-resolución del import.
touch "$HOME/.config/alacritty/alacritty.toml" 2>/dev/null || true

# swaync no relee el CSS con una señal: necesita su propio comando. Best-effort.
swaync-client --reload-css >/dev/null 2>&1 || true

# ── Greeter de GDM ──────────────────────────────────────────────────────────
# Vive en /usr/share (gnome-shell-theme.gresource), así que necesita root: sin
# sudo sin contraseña no se puede automatizar, sólo se avisa.
# ponytail: nada de askpass ni pkexec acá; el greeter cambia una vez por tema y
# el aviso alcanza. Con gdm/sudoers-tendro-gdm instalada corre sola.
GDM_THEMER=/usr/local/bin/tendro-gdm-theme
if [[ -x $GDM_THEMER ]]; then
    # La regla NOPASSWD (gdm/sudoers-tendro-gdm) cubre SÓLO este script: no
    # sirve `sudo -n true` para preguntar, se intenta el comando directo.
    sudo -n "$GDM_THEMER" "$THEME" 2>/dev/null \
        || echo "  greeter de GDM: corré  sudo $GDM_THEMER $THEME"
fi

# alacritty releé solo (live_config_reload). Konsole y hyprlock toman el tema al
# abrirse: no hay forma de recargarlos en caliente.
echo "tema: $THEME  (paleta TendroSettings: $DS_THEME)"
if pidof konsole >/dev/null 2>&1; then
    echo "  konsole: cerrá TODAS las ventanas; un proceso vivo cachea el esquema"
fi
echo "  hyprlock aplica en el próximo bloqueo"
