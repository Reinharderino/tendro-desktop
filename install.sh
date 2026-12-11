#!/usr/bin/env bash
# tendro-desktop — instala el escritorio Tendro (Hyprland + Quickshell, forma hud) en un
# Arch / CachyOS recién instalado. Se puede volver a correr para actualizar.
#
# Uso: ./install.sh [etapas] [opciones]
#   etapas:   --base --config --extras --apps --system --all
#             (sin etapas: base + config + extras, y pregunta por apps y system)
#   opciones: --theme <nombre>  tema inicial (por defecto: whiteout)
#             --yes             no preguntar (acepta los valores por defecto)
#             --dry-run         mostrar lo que haría sin cambiar nada
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$REPO/lib/common.sh"

DATA="$HOME/.local/share/tendro"           # clones de TendroSettings / hyprfm, wallpapers
STATE="$HOME/.local/state/tendro-desktop"  # respaldos
THEME="whiteout"
DO_BASE=0 DO_CONFIG=0 DO_EXTRAS=0 DO_APPS=0 DO_SYSTEM=0 ANY=0
DRY_RUN=0 ASSUME_YES=0

while (($#)); do
    case $1 in
        --base) DO_BASE=1 ANY=1 ;; --config) DO_CONFIG=1 ANY=1 ;; --extras) DO_EXTRAS=1 ANY=1 ;;
        --apps) DO_APPS=1 ANY=1 ;; --system) DO_SYSTEM=1 ANY=1 ;;
        --all) DO_BASE=1 DO_CONFIG=1 DO_EXTRAS=1 DO_APPS=1 DO_SYSTEM=1 ANY=1 ;;
        --theme) THEME=$2; shift ;;
        --yes|-y) ASSUME_YES=1 ;; --dry-run|-n) DRY_RUN=1 ;;
        -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
        *) die "opción desconocida: $1 (ver --help)" ;;
    esac
    shift
done
export DRY_RUN ASSUME_YES
if ((ANY == 0)); then
    DO_BASE=1 DO_CONFIG=1 DO_EXTRAS=1
    ask "¿Instalar también las apps del dock (VS Code, Chrome, Vesktop, Steam…)?" n && DO_APPS=1
    ask "¿Configurar el sistema (login GDM con tema, red, bluetooth)? Pide sudo." n && DO_SYSTEM=1
fi

# ── 0. Comprobaciones ────────────────────────────────────────────────────────────
preflight() {
    step "Comprobaciones"
    [[ $EUID -ne 0 ]] || die "no lo corras como root: usa tu usuario (pide sudo cuando hace falta)"
    command -v pacman >/dev/null || die "esto es para Arch / CachyOS (no hay pacman)"
    ok "Arch-based, usuario $USER"
    [[ $DRY_RUN == 1 ]] || wait_pacman_lock
    if ! command -v paru >/dev/null; then
        step "Instalando paru (AUR)"
        run sudo pacman -S --needed --noconfirm base-devel git
        local tmp; tmp=$(mktemp -d)
        run git clone https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
        ( cd "$tmp/paru-bin" && run makepkg -si --noconfirm )
        rm -rf "$tmp"
    fi
    command -v paru >/dev/null || [[ $DRY_RUN == 1 ]] || die "no se pudo instalar paru"
    ok "paru disponible"
}

# ── 1. Paquetes base ─────────────────────────────────────────────────────────────
stage_base() {
    step "Paquetes del escritorio"
    install_pkgs "$REPO/packages/build.txt"
    install_pkgs "$REPO/packages/base.txt"
    install_pkgs "$REPO/packages/fonts.txt"
}

# ── 2. Config ────────────────────────────────────────────────────────────────────
stage_config() {
    step "Config (respaldo de lo existente + copia del repo)"
    local ts; ts=$(date +%Y%m%d-%H%M%S)
    local backup="$STATE/backup-$ts"
    while IFS= read -r -d '' dir; do
        local rel=${dir#"$REPO/config/"}
        local dst="$HOME/$rel"
        if [[ -e $dst ]]; then
            run mkdir -p "$backup/$(dirname "$rel")"
            run cp -a "$dst" "$backup/$rel"
        fi
        run mkdir -p "$dst"
        # Encima de lo existente: lo que no está en el repo (local.lua, settings de la
        # máquina) se conserva. El respaldo completo queda en $backup.
        run cp -a "$REPO/config/$rel/." "$dst/"
    done < <(find "$REPO/config" -mindepth 2 -maxdepth 3 -type d \( -path '*/.config/*' -o -path '*/.local/share/*' \) -prune -print0)
    [[ -d $backup ]] && ok "respaldo: $backup"

    # @HOME@ -> tu home
    if [[ $DRY_RUN == 0 ]]; then
        local n=0 f
        while IFS= read -r f; do sed -i "s#@HOME@#$HOME#g" "$f"; n=$((n + 1)); done < <(
            grep -rlI '@HOME@' "$HOME/.config/hypr" "$HOME/.config/quickshell" "$HOME/.config/waybar" \
                "$HOME/.config/swaync" "$HOME/.config/anyrun" "$HOME/.config/wofi" "$HOME/.config/alacritty" \
                "$HOME/.config/hyprfm" "$HOME/.local/share/konsole" 2>/dev/null || true)
        ok "rutas ajustadas a $HOME en $n archivos"
    fi
    run find "$HOME/.config/hypr/scripts" "$HOME/.config/hypr/gdm" "$HOME/.config/waybar" -maxdepth 1 -name '*.sh' -exec chmod +x {} +
    run chmod +x "$HOME/.config/hypr/gdm/tendro-gdm-theme" "$HOME/.config/hypr/gdm/tendro-gdm-hud.py" 2>/dev/null || true

    # Defaults de la máquina (sólo si no existen: nunca pisa lo tuyo)
    local S="$HOME/.config/hypr/settings"
    run mkdir -p "$S"
    if [[ ! -f $S/shell.json ]]; then
        [[ $DRY_RUN == 1 ]] || printf '{\n  "mode": "quickshell",\n  "bar": "quickshell",\n  "shape": "hud",\n  "color": "theme"\n}\n' > "$S/shell.json"
        ok "forma hud por defecto (settings/shell.json)"
    fi
    local wp
    for wp in "$REPO"/assets/wallpapers/*; do
        run install -Dm644 "$wp" "$DATA/wallpapers/$(basename "$wp")"
    done
    # Carpetas del selector de wallpaper (SUPER+SHIFT+B). Sin monitores: los fija el
    # primer wallpaper que elijas.
    if [[ ! -f $S/wallpaper.json ]]; then
        [[ $DRY_RUN == 1 ]] || printf '{\n  "folders": ["%s", "~/Imágenes", "~/Pictures"],\n  "monitors": {}\n}\n' \
            "$DATA/wallpapers" > "$S/wallpaper.json"
        ok "selector de wallpaper: $DATA/wallpapers (settings/wallpaper.json)"
    fi
    if [[ ! -f $HOME/.config/hypr/hyprpaper.conf ]]; then
        [[ $DRY_RUN == 1 ]] || printf 'splash = false\n\nwallpaper {\n    monitor =\n    path = %s\n    fit_mode = cover\n}\n' \
            "$DATA/wallpapers/tendro-grid.png" > "$HOME/.config/hypr/hyprpaper.conf"
        ok "wallpaper por defecto"
    fi
    if [[ ! -f $HOME/.config/hypr/local.lua ]]; then
        run install -Dm644 "$REPO/local.example/hypr/local.lua" "$HOME/.config/hypr/local.lua"
        ok "capa personal de ejemplo en ~/.config/hypr/local.lua (monitores automáticos)"
    fi

    # Servicios de usuario
    local U="$HOME/.config/systemd/user"
    run install -Dm644 "$REPO/systemd/user/quickshell.service" "$U/quickshell.service"
    run install -Dm644 "$REPO/systemd/user/hyprland-session.target" "$U/hyprland-session.target"
    if is_nvidia; then
        run install -Dm644 "$REPO/systemd/user/quickshell.service.d/nvidia.conf" "$U/quickshell.service.d/nvidia.conf"
        ok "NVIDIA detectada: ajuste anti-fugas de Quickshell"
    fi
    # En modo quickshell las notificaciones las sirve qs: swaync enmascarado (como shell-mode.sh)
    run systemctl --user mask swaync.service 2>/dev/null || true
    run systemctl --user daemon-reload 2>/dev/null || true
    ok "servicios de usuario"
}

# ── 3. Extras ────────────────────────────────────────────────────────────────────
stage_extras() {
    step "TendroSettings (ajustes + loader Lua de hyprland.lua)"
    local TS="$DATA/tendrosettings"
    if [[ -d $TS/.git ]]; then run git -C "$TS" pull --ff-only || warn "pull de TendroSettings falló; sigo con lo local"
    else run git clone https://github.com/Reinharderino/tendrosettings.git "$TS"; fi
    run bash "$TS/install.sh"
    if [[ ! -e $HOME/.config/hypr/scripts/wallpaper-swww.sh ]]; then
        run ln -s "$TS/scripts/wallpaper-swww.sh" "$HOME/.config/hypr/scripts/wallpaper-swww.sh"
    fi
    ok "TendroSettings en $TS"

    step "hyprfm y hyprmosaic"
    run env HYPRFM_DIR="$DATA/hyprfm" bash "$HOME/.config/hypr/scripts/install-extras.sh" all \
        || warn "falló la compilación de algún extra (ver arriba); el escritorio funciona igual"

    step "Fuentes cyber (forma hud)"
    local FD="$HOME/.local/share/fonts/tendro-cyber" p
    run mkdir -p "$FD"
    while IFS= read -r p; do
        [[ -f $FD/$(basename "$p") ]] && continue
        run curl -fsSL -o "$FD/$(basename "$p")" "https://raw.githubusercontent.com/google/fonts/main/$p" || warn "no se pudo bajar $p"
    done < <(grep -vE '^\s*(#|$)' "$REPO/packages/fonts-google.txt")
    run fc-cache -f "$FD" >/dev/null
    ok "fuentes en $FD"

    # Plugins de hyprpm + hyprmosaic + tema: necesitan la sesión de Hyprland corriendo
    # (hyprpm compila contra esa versión). Si no está, queda anotado y hyprland.lua
    # abre tendro-firstrun.sh en una terminal al primer inicio de sesión.
    step "Plugins y tema inicial"
    run mkdir -p "$STATE"
    if [[ $DRY_RUN == 1 ]]; then
        echo "  [dry-run] escribiría $STATE/firstrun (REPO, THEME)"
    else
        printf 'REPO=%q\nTHEME=%q\n' "$REPO" "$THEME" > "$STATE/firstrun"
    fi
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        run "$HOME/.config/hypr/scripts/tendro-firstrun.sh" </dev/null \
            || warn "tendro-firstrun falló; se reintenta al próximo inicio de sesión"
    else
        ok "se completa solo al entrar a Hyprland (se abre una terminal; puede pedir sudo)"
    fi
}

# ── 4. Apps ──────────────────────────────────────────────────────────────────────
stage_apps() {
    step "Apps del dock"
    install_pkgs "$REPO/packages/apps.txt"
}

# ── 5. Sistema ───────────────────────────────────────────────────────────────────
stage_system() {
    step "Sistema (sudo)"
    install_pkgs "$REPO/packages/system.txt"
    run sudo systemctl enable --now NetworkManager.service || warn "no se pudo habilitar NetworkManager"
    run sudo systemctl enable bluetooth.service || warn "no se pudo habilitar bluetooth"

    local dm; dm=$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)
    if [[ -z $dm ]]; then
        ask "No hay gestor de login activo. ¿Habilitar GDM?" s && run sudo systemctl enable gdm.service
    elif [[ $dm != *gdm* ]]; then
        warn "tu gestor de login es $(basename "$dm"): el tema de GDM se instala pero no se usará"
    fi
    if ask "¿Instalar el tema del login (GDM, capa hud)?" s; then
        run sudo "$HOME/.config/hypr/gdm/install.sh" "$THEME"
        if ask "¿Permitir que cambiar de tema actualice el login sin pedir contraseña (regla sudoers)?" s; then
            local tmp; tmp=$(mktemp)
            sed "s/^tendro /$USER /" "$HOME/.config/hypr/gdm/sudoers-tendro-gdm" > "$tmp"
            run sudo visudo -cf "$tmp" && run sudo install -m 0440 -o root -g root "$tmp" /etc/sudoers.d/tendro-gdm
            rm -f "$tmp"
        fi
    fi
}

# ── Ejecución ────────────────────────────────────────────────────────────────────
[[ $DRY_RUN == 1 ]] && warn "modo --dry-run: no se cambia nada"
preflight
((DO_BASE))   && stage_base
((DO_CONFIG)) && stage_config
((DO_EXTRAS)) && stage_extras
((DO_APPS))   && stage_apps
((DO_SYSTEM)) && stage_system

step "Listo"
cat <<MSG
  · Cerrá sesión y elegí "Hyprland" en el login.
  · Atajos: SUPER+F1 (lista completa). Ajustes: TendroSettings en el lanzador.
  · Tu capa personal (monitores, programas propios): ~/.config/hypr/local.lua
  · Respaldos de tu config anterior: $STATE
MSG
