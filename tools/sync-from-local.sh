#!/usr/bin/env bash
# Copia la config VIVA de esta máquina al repo (config/), limpia de lo personal.
# La corre el dueño del rice cuando cambia algo; el instalador hace el camino inverso.
#
#   · excluye: capa personal (local.lua), generados, respaldos, binarios, wallpapers
#   · reemplaza la ruta de tu home por @HOME@ (install.sh la vuelve a poner)
#
# Uso: tools/sync-from-local.sh [--home DIR]   (DIR por defecto: $HOME)
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_HOME="$HOME"
[[ ${1:-} == --home ]] && SRC_HOME="$2"
OUT="$REPO/config"

# "origen relativo a $SRC_HOME|destino relativo a config/"
MAP=(
    ".config/hypr|.config/hypr"
    ".config/quickshell|.config/quickshell"
    ".config/waybar|.config/waybar"
    ".config/swaync|.config/swaync"
    ".config/anyrun|.config/anyrun"
    ".config/wofi|.config/wofi"
    ".config/alacritty|.config/alacritty"
    ".config/nwg-dock-hyprland|.config/nwg-dock-hyprland"
    ".config/hyprfm|.config/hyprfm"
    ".local/share/konsole|.local/share/konsole"
)

# Patrones excluidos (rsync-style, relativos a cada carpeta).
EXCLUDES=(
    '*.bak*' '*.v0[0-9]' '*.nuevo' '*.nuevo.*' '*.roto*' '*antes-de-probar*' '*.so' '__pycache__' '*.pyc'
    'backups' '.backups' 'settings/.backups'
    # capa personal de esta máquina
    'local.lua' 'pkg-native.txt' 'pkg-aur.txt' 'hyprpaper.conf'
    'settings/wallpaper.json' 'settings/workspaces.json'
    # generados en cada máquina
    'settings/dynamic.json' 'settings/hud_active.json' 'settings/shell.json' 'settings/monitors.json'
    # enlaces a TendroSettings (los crea el instalador / su install.sh)
    'settings/init.lua' 'scripts/wallpaper-swww.sh'
    # binarios de compilación de los plugins
    'plugins/*/*.so'
)

need() { command -v "$1" >/dev/null || { echo "falta $1" >&2; exit 1; }; }
need rsync

rm -rf "$OUT"
for entry in "${MAP[@]}"; do
    src="$SRC_HOME/${entry%%|*}"
    dst="$OUT/${entry##*|}"
    [[ -d $src ]] || { echo "  (no existe $src, se salta)"; continue; }
    mkdir -p "$dst"
    args=(-a --delete)
    for e in "${EXCLUDES[@]}"; do args+=(--exclude "$e"); done
    rsync "${args[@]}" "$src/" "$dst/"
    echo "  $src -> config/${entry##*|}"
done

# Ruta del home -> @HOME@ (sólo archivos de texto; los symlinks relativos no se tocan).
HOME_RE=$(printf '%s' "$SRC_HOME" | sed 's/[.[\*^$/]/\\&/g')
mapfile -t TXT < <(grep -rlI -- "$SRC_HOME" "$OUT" 2>/dev/null || true)
for f in "${TXT[@]}"; do sed -i "s/$HOME_RE/@HOME@/g" "$f"; done
echo "  $SRC_HOME -> @HOME@ en ${#TXT[@]} archivos"

# Symlinks absolutos que apunten a tu home quedarían rotos en otra máquina: avisar.
while IFS= read -r l; do
    t=$(readlink "$l")
    [[ $t == /* ]] && echo "  AVISO: symlink absoluto $l -> $t"
done < <(find "$OUT" -type l)
echo "listo: $(find "$OUT" -type f | wc -l) archivos en config/"
