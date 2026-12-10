#!/usr/bin/env bash
# Pone una imagen de wallpaper en TODOS los monitores. Lo usa el selector de
# Quickshell (WallpaperPicker.qml); sirve igual desde la terminal.
#
# Uso: wallpaper-set.sh <imagen>
#
# No reimplementa nada: llama al caso de uso ApplyWallpaper de hypr-ajustes, el
# dueño de wallpaper.json y hyprpaper.conf (valida, respalda, aplica por IPC).
# Con color dinámico, Tokens.qml ve el cambio de wallpaper.json y regenera la
# paleta; acá se regenera también al final porque se escribe una vez por
# monitor y el watcher puede leer el archivo a medio camino.
set -euo pipefail

IMG="${1:?uso: $(basename "$0") <imagen>}"
source "$(dirname "$(readlink -f "$0")")/ajustes-env.sh"
[[ -n $AJUSTES && -n $AJUSTES_PY ]] || { echo "wallpaper-set: TendroSettings no encontrado" >&2; exit 1; }

MONITORS=$(hyprctl monitors -j | python3 -c 'import json,sys; print(" ".join(m["name"] for m in json.load(sys.stdin)))')

( cd "$AJUSTES" && "$AJUSTES_PY" - "$IMG" $MONITORS <<'PY'
import sys
from pathlib import Path
from ajustes.config import SETTINGS_DIR, HYPRPAPER_CONF
from ajustes.core.apply_wallpaper import ApplyWallpaper
from ajustes.core.config_store import ConfigStore
from ajustes.core.hyprland_bridge import HyprctlBridge
from ajustes.core.wallpaper import WallpaperSettings

img, monitors = Path(sys.argv[1]).expanduser().resolve(), sys.argv[2:]
store = ConfigStore(settings_dir=SETTINGS_DIR)
use_case = ApplyWallpaper(store=store, bridge=HyprctlBridge(), hyprpaper_conf_path=HYPRPAPER_CONF)
settings = WallpaperSettings.from_dict(store.read("wallpaper"))
for mon in monitors:
    settings = use_case.execute(settings, monitor=mon, image_path=img).settings
print(f"wallpaper: {img.name} -> {' '.join(monitors)}")
PY
)

if [[ $(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("color",""))' \
        "$HOME/.config/hypr/settings/shell.json" 2>/dev/null) == dynamic ]]; then
    "$HOME/.config/hypr/scripts/wallpaper-palette.py" >/dev/null && hyprctl reload >/dev/null
fi
