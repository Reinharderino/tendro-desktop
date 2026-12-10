#!/usr/bin/env bash
# Instala/actualiza las piezas del escritorio que NO son config y por eso no viven en
# los dotfiles como archivos sueltos: se compilan en cada máquina.
#
#   · hyprfm      explorador de archivos (Rust) + su plugin de Hyprland (C++).
#                 Repo propio: https://github.com/Reinharderino/hyprfm
#                 Su config (~/.config/hyprfm/config.toml) sí está en los dotfiles.
#   · hyprmosaic  plugin de Hyprland (mosaico al abrir/enfocar, explosión al cerrar).
#                 El código vive en los dotfiles: ~/.config/hypr/plugins/hyprmosaic.
#
# Uso: install-extras.sh [hyprfm|hyprmosaic|all]   (por defecto: all)
# Después de actualizar Hyprland hay que volver a correrlo: los plugins se compilan
# contra la versión exacta instalada.
set -euo pipefail

WHAT="${1:-all}"
HYPRFM_DIR="${HYPRFM_DIR:-$HOME/Proyectos/hyprfm}"   # el instalador de tendro-desktop lo pone en ~/.local/share/tendro/hyprfm
HYPRFM_REPO="https://github.com/Reinharderino/hyprfm.git"
MOSAIC_DIR="$HOME/.config/hypr/plugins/hyprmosaic"

need() { command -v "$1" >/dev/null || { echo "falta '$1' ($2)" >&2; exit 1; }; }

install_hyprfm() {
    need git "pacman -S git"; need cargo "rustup"; need make "base-devel"
    if [[ ! -d $HYPRFM_DIR/.git ]]; then
        echo "» clonando hyprfm en $HYPRFM_DIR"
        git clone "$HYPRFM_REPO" "$HYPRFM_DIR"
    else
        echo "» hyprfm: git pull"
        git -C "$HYPRFM_DIR" pull --ff-only || echo "  (pull falló: sigo con lo local)"
    fi
    echo "» compilando hyprfm (app + plugin)"
    cargo build --release --manifest-path "$HYPRFM_DIR/Cargo.toml"
    install -Dm755 "$HYPRFM_DIR/target/release/hyprfm" "$HOME/.local/bin/hyprfm"
    make -C "$HYPRFM_DIR/plugin" all
    echo "  listo: ~/.local/bin/hyprfm y $HYPRFM_DIR/plugin/hyprfm.so"
}

install_hyprmosaic() {
    need make "base-devel"; need pkg-config "pkgconf"
    echo "» compilando hyprmosaic"
    make -C "$MOSAIC_DIR"
    echo "  listo: $MOSAIC_DIR/hyprmosaic.so"
    echo "  cargar:  hyprctl plugin load $MOSAIC_DIR/hyprmosaic.so"
}

case "$WHAT" in
    hyprfm)     install_hyprfm ;;
    hyprmosaic) install_hyprmosaic ;;
    all)        install_hyprfm; install_hyprmosaic ;;
    *) echo "uso: $(basename "$0") [hyprfm|hyprmosaic|all]" >&2; exit 1 ;;
esac
