# shellcheck shell=bash
# Ubica TendroSettings (hypr-ajustes) y su Python. Lo sourcean theme.sh y
# wallpaper-set.sh, así ninguno tiene la ruta escrita a mano.
#   AJUSTES     carpeta del repo de TendroSettings
#   AJUSTES_PY  intérprete con el paquete `ajustes` disponible
# Orden: $TENDRO_SETTINGS_DIR > /mnt/Crucial/hypr-ajustes (máquina de origen) >
#        ~/.local/share/tendro/tendrosettings (lo instala tendro-desktop).
for _cand in "${TENDRO_SETTINGS_DIR:-}" /mnt/Crucial/hypr-ajustes "$HOME/.local/share/tendro/tendrosettings"; do
    if [[ -n $_cand && -d $_cand/ajustes ]]; then AJUSTES=$_cand; break; fi
done
AJUSTES="${AJUSTES:-}"
AJUSTES_PY=""
if [[ -n $AJUSTES && -x $AJUSTES/.venv/bin/python ]]; then
    AJUSTES_PY="$AJUSTES/.venv/bin/python"                       # entorno de desarrollo
elif [[ -x $HOME/.local/share/pipx/venvs/tendrosettings/bin/python ]]; then
    AJUSTES_PY="$HOME/.local/share/pipx/venvs/tendrosettings/bin/python"   # instalado con pipx
elif [[ -n $AJUSTES ]]; then
    AJUSTES_PY="python3"                                         # último recurso: desde el repo
fi
unset _cand
