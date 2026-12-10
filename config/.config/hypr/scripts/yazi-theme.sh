#!/usr/bin/env bash
# Genera los temas que siguen a los 7 tokens del design system (y, con color
# dinámico, a la paleta del wallpaper): Yazi, Fresh, starship, Alacritty, Qt
# (qt-palette.py) y GTK4. El nombre quedó de cuando sólo hacía Yazi.
#   · Lo llaman theme.sh (al aplicar un tema) y wallpaper-palette.py (cada vez
#     que se regenera la paleta dinámica). A mano: yazi-theme.sh
#   · Yazi lee el tema al abrir: las ventanas ya abiertas no cambian.
set -euo pipefail

SETTINGS="$HOME/.config/hypr/settings"
OUT="$HOME/.config/yazi/theme.toml"

tok() {   # tok <nombre>: de dynamic.json si el color es dinámico, si no de theme.css
    local v=""
    if grep -q '"color": *"dynamic"' "$SETTINGS/shell.json" 2>/dev/null && [[ -f $SETTINGS/dynamic.json ]]; then
        v=$(sed -nE "s/.*\"$1\": *\"(#[0-9a-fA-F]{6})\".*/\1/p" "$SETTINGS/dynamic.json")
    fi
    [[ -n $v ]] || v=$(sed -nE "s/@define-color $1 (#[0-9a-fA-F]{6});/\1/p" "$SETTINGS/theme.css")
    [[ -n $v ]] || { echo "yazi-theme: falta el token $1" >&2; exit 1; }
    printf '%s' "$v"
}

BG=$(tok bg); SURFACE=$(tok surface); TEXT=$(tok text); MUTED=$(tok text_muted)
ACCENT=$(tok accent); ACCENT2=$(tok accent2)

mkdir -p "$(dirname "$OUT")"
cat > "$OUT" <<EOF
# Generado por ~/.config/hypr/scripts/yazi-theme.sh desde el tema activo.
# No editar a mano: se reescribe al cambiar de tema o de wallpaper dinámico.

[mgr]
cwd = { fg = "$ACCENT", bold = true }
hovered = { fg = "$BG", bg = "$ACCENT" }
preview_hovered = { underline = true }
find_keyword = { fg = "$ACCENT2", bold = true, italic = true }
find_position = { fg = "$ACCENT2", bg = "reset", bold = true, italic = true }
marker_copied = { fg = "$ACCENT2", bg = "$ACCENT2" }
marker_cut = { fg = "$ACCENT", bg = "$ACCENT" }
marker_marked = { fg = "$MUTED", bg = "$MUTED" }
marker_selected = { fg = "$ACCENT2", bg = "$ACCENT2" }
count_copied = { fg = "$BG", bg = "$ACCENT2" }
count_cut = { fg = "$BG", bg = "$ACCENT" }
count_selected = { fg = "$BG", bg = "$ACCENT2" }
border_symbol = "│"
border_style = { fg = "$SURFACE" }

[tabs]
active = { fg = "$BG", bg = "$ACCENT", bold = true }
inactive = { fg = "$MUTED", bg = "$SURFACE" }

[mode]
normal_main = { fg = "$BG", bg = "$ACCENT", bold = true }
normal_alt = { fg = "$ACCENT", bg = "$SURFACE" }
select_main = { fg = "$BG", bg = "$ACCENT2", bold = true }
select_alt = { fg = "$ACCENT2", bg = "$SURFACE" }
unset_main = { fg = "$BG", bg = "$MUTED", bold = true }
unset_alt = { fg = "$MUTED", bg = "$SURFACE" }

[status]
overall = { fg = "$TEXT", bg = "$SURFACE" }
progress_label = { fg = "$TEXT", bold = true }
progress_normal = { fg = "$ACCENT", bg = "$SURFACE" }
progress_error = { fg = "$ACCENT", bg = "$SURFACE" }
perm_type = { fg = "$ACCENT2" }
perm_read = { fg = "$ACCENT" }
perm_write = { fg = "$ACCENT2" }
perm_exec = { fg = "$TEXT" }
perm_sep = { fg = "$MUTED" }

[filetype]
rules = [
  { mime = "image/*", fg = "$ACCENT2" },
  { mime = "{audio,video}/*", fg = "$ACCENT" },
  { mime = "application/{zip,gzip,x-tar,x-7z-compressed,x-rar,x-xz,zstd}", fg = "$ACCENT" },
  { url = "*/", fg = "$TEXT", bold = true },
  { url = "*", fg = "$MUTED" },
]
EOF
echo "yazi: tema escrito en $OUT"

# ── Fresh (editor) ───────────────────────────────────────────────────────────
# Mismo origen de colores; Fresh usa RGB en arreglos. Tema "shell", elegido en
# ~/.config/fresh/config.json. ponytail: va en este script para no tocar a quienes
# lo llaman; separarlo si algún día crece.
rgb() { printf '[%d, %d, %d]' "0x${1:1:2}" "0x${1:3:2}" "0x${1:5:2}"; }
mix() {   # mix <hex a> <hex b> <% de b>: color intermedio
    local i out=""
    for i in 1 3 5; do
        out+=$(printf '%d, ' $(( (0x${1:i:2} * (100 - $3) + 0x${2:i:2} * $3) / 100 )))
    done
    printf '[%s]' "${out%, }"
}
FOUT="$HOME/.config/fresh/themes/shell.json"
mkdir -p "$(dirname "$FOUT")"
B=$(rgb "$BG"); S=$(rgb "$SURFACE"); T=$(rgb "$TEXT"); M=$(rgb "$MUTED")
A=$(rgb "$ACCENT"); A2=$(rgb "$ACCENT2"); ERR="[230, 90, 100]"
LINE=$(mix "$BG" "$SURFACE" 60); SEL=$(mix "$SURFACE" "$ACCENT2" 30); HOV=$(mix "$SURFACE" "$TEXT" 10)
cat > "$FOUT" <<EOF
{
  "name": "shell",
  "editor": {
    "bg": $B, "fg": $T, "cursor": $A, "selection_bg": $SEL, "current_line_bg": $LINE,
    "line_number_fg": $M, "line_number_bg": $B, "whitespace_indicator_fg": $S,
    "whitespace_indicator_selected_fg": $M, "bracket_match_fg": $A,
    "indent_rainbow_1": $M, "indent_rainbow_2": $M, "indent_rainbow_3": $M,
    "indent_rainbow_4": $M, "indent_rainbow_5": $M, "indent_rainbow_6": $M,
    "bracket_rainbow_1": $A, "bracket_rainbow_2": $A2, "bracket_rainbow_3": $T,
    "bracket_rainbow_4": $A, "bracket_rainbow_5": $A2, "bracket_rainbow_6": $T,
    "diff_add_highlight_bg": $(mix "$BG" "$ACCENT2" 30), "diff_remove_highlight_bg": $(mix "$BG" "#e65a64" 30)
  },
  "ui": {
    "tab_active_fg": $B, "tab_active_bg": $A, "tab_inactive_fg": $M, "tab_inactive_bg": $S,
    "tab_separator_bg": $B, "status_bar_fg": $T, "status_bar_bg": $S,
    "status_palette_fg": $B, "status_palette_bg": $A, "prompt_fg": $T, "prompt_bg": $S,
    "prompt_selection_fg": $B, "prompt_selection_bg": $A2,
    "popup_border_fg": $M, "popup_bg": $S, "popup_text_fg": $T,
    "popup_selection_bg": $A2, "popup_selection_fg": $B, "text_input_selection_bg": $SEL,
    "menu_fg": $T, "menu_highlight_bg": $A, "menu_highlight_fg": $B,
    "menu_hover_bg": $HOV, "menu_hover_fg": $T,
    "suggestion_bg": $S, "suggestion_selected_bg": $SEL,
    "help_bg": $B, "help_fg": $T, "help_key_fg": $A, "help_separator_fg": $M,
    "help_indicator_fg": $A, "help_indicator_bg": $B, "split_separator_fg": $S,
    "scrollbar_track_fg": $B, "scrollbar_thumb_fg": $S,
    "scrollbar_track_hover_fg": $S, "scrollbar_thumb_hover_fg": $M,
    "settings_selected_bg": $A2, "settings_selected_fg": $B,
    "file_explorer_pinned_bg": $LINE, "tour_step_bg": $S,
    "blame_header_fg": $T, "blame_header_bg": $S, "semantic_highlight_bg": $LINE
  },
  "search": {
    "match_bg": $(mix "$BG" "$ACCENT" 45), "match_fg": $T,
    "current_match_bg": $A, "current_match_fg": {"color": $B, "modifier": ["bold"]}
  },
  "diagnostic": {
    "error_fg": $ERR, "error_bg": $(mix "$BG" "#e65a64" 15),
    "warning_fg": $A, "warning_bg": $(mix "$BG" "$ACCENT" 12),
    "info_fg": $A2, "info_bg": $B, "hint_fg": $M, "hint_bg": $B
  },
  "syntax": {
    "keyword": $A, "string": $A2, "comment": $M, "function": $T, "type": $A2,
    "variable": $T, "variable_builtin": $A, "constant": $A, "operator": $M,
    "punctuation_bracket": $M, "punctuation_delimiter": $M
  }
}
EOF
echo "fresh: tema escrito en $FOUT"

# ── starship (prompt de bash) ────────────────────────────────────────────────
# Sólo con color dinámico: la paleta [palettes.dynamic] va al final de
# starship.toml (se reemplaza entera) y la línea `palette` apunta a ella. En
# modo tema no se toca: theme.sh ya eligió la paleta fija del tema.
SCONF="$HOME/.config/starship.toml"
if [[ -f $SCONF ]] && grep -q '"color": *"dynamic"' "$SETTINGS/shell.json" 2>/dev/null; then
    sed -i '/^# Paleta dinámica (generada/,$d' "$SCONF"
    cat >> "$SCONF" <<EOF
# Paleta dinámica (generada por yazi-theme.sh desde dynamic.json; no editar)
[palettes.dynamic]
color_fg0 = '$TEXT'
color_bg1 = '$SURFACE'
color_bg3 = '$(printf '#%02x%02x%02x' $(mix "$SURFACE" "$MUTED" 35 | tr -d '[],'))'
color_blue = '$ACCENT2'
color_aqua = '$ACCENT2'
color_green = '$ACCENT2'
color_accent = '$ACCENT'
color_purple = '$ACCENT'
color_red = '$ACCENT'
color_yellow = '$ACCENT'
EOF
    sed -i "s/^palette = .*/palette = 'dynamic'/" "$SCONF"
    echo "starship: paleta dinámica"
fi

# ── Alacritty (terminal) ─────────────────────────────────────────────────────
# Con color dinámico, bloque al final de alacritty.toml: el archivo principal
# pisa al import del tema, así que sólo fondo/texto/cursor/selección siguen al
# wallpaper y los ANSI quedan los del tema. Sin dinámico se borra el bloque.
# Alacritty recarga solo al cambiar el archivo.
ACONF="$HOME/.config/alacritty/alacritty.toml"
if [[ -f $ACONF ]]; then
    sed -i '/^# Colores dinámicos (generados/,$d' "$ACONF"
    if grep -q '"color": *"dynamic"' "$SETTINGS/shell.json" 2>/dev/null; then
        hex() { printf '#%02x%02x%02x' $(mix "$@" | tr -d '[],'); }
        cat >> "$ACONF" <<AEOF
# Colores dinámicos (generados por yazi-theme.sh desde dynamic.json; no editar)
[colors.primary]
background = "$SURFACE"
foreground = "$TEXT"

[colors.cursor]
text = "$SURFACE"
cursor = "$ACCENT2"

[colors.selection]
text = "$TEXT"
background = "$(hex "$SURFACE" "$ACCENT2" 30)"
AEOF
        echo "alacritty: colores dinámicos"
    fi
fi

# ── Qt (qt6ct) ───────────────────────────────────────────────────────────────
# Dolphin, Kate, Okular, Gwenview, Ark, VLC. theme.sh apunta qt6ct a este archivo.
"$(dirname "$0")/qt-palette.py" "$BG" "$SURFACE" "$TEXT" "$MUTED" "$ACCENT" \
    "$(grep -q '"color": *"dynamic"' "$SETTINGS/shell.json" 2>/dev/null && echo dinámico || echo tema)" \
    && echo "qt6ct: paleta escrita"

# ── GTK4 / libadwaita ────────────────────────────────────────────────────────
# Nautilus, Configuración, pavucontrol. libadwaita respeta los colores con
# nombre redefinidos en ~/.config/gtk-4.0/gtk.css. Las apps abiertas cambian al
# reabrirse. GTK3 (blueman) los toma sólo con el tema adw-gtk3 (paquete
# adw-gtk-theme), que theme.sh elige si está instalado.
ACC_FG=$(python3 -c '
import sys
r,g,b=(int(sys.argv[1][i:i+2],16)/255 for i in (1,3,5))
f=lambda c: c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
print("#000000" if 0.2126*f(r)+0.7152*f(g)+0.0722*f(b) > 0.35 else "#ffffff")' "$ACCENT")
hex() { printf '#%02x%02x%02x' $(mix "$@" | tr -d '[],'); }
GTKCSS=$(cat <<GEOF
/* Generado por yazi-theme.sh desde el tema activo; no editar a mano. */
@define-color accent_color $ACCENT;
@define-color accent_bg_color $ACCENT;
@define-color accent_fg_color $ACC_FG;
@define-color window_bg_color $BG;
@define-color window_fg_color $TEXT;
@define-color view_bg_color $BG;
@define-color view_fg_color $TEXT;
@define-color headerbar_bg_color $SURFACE;
@define-color headerbar_fg_color $TEXT;
@define-color headerbar_backdrop_color $BG;
@define-color sidebar_bg_color $SURFACE;
@define-color sidebar_fg_color $TEXT;
@define-color sidebar_backdrop_color $(hex "$SURFACE" "$BG" 50);
@define-color secondary_sidebar_bg_color $(hex "$SURFACE" "$BG" 30);
@define-color card_bg_color $SURFACE;
@define-color card_fg_color $TEXT;
@define-color dialog_bg_color $SURFACE;
@define-color dialog_fg_color $TEXT;
@define-color popover_bg_color $SURFACE;
@define-color popover_fg_color $TEXT;
@define-color thumbnail_bg_color $SURFACE;
GEOF
)
# GTK3 con adw-gtk3 entiende los mismos nombres (blueman y otras apps GTK3).
for v in 3.0 4.0; do mkdir -p "$HOME/.config/gtk-$v"; printf '%s\n' "$GTKCSS" > "$HOME/.config/gtk-$v/gtk.css"; done
echo "gtk3/gtk4: colores escritos"
