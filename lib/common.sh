# shellcheck shell=bash
# Funciones comunes de install.sh.

c_info=$'\e[1;36m'; c_ok=$'\e[1;32m'; c_warn=$'\e[1;33m'; c_err=$'\e[1;31m'; c_off=$'\e[0m'
step() { printf '\n%s» %s%s\n' "$c_info" "$*" "$c_off"; }
ok()   { printf '  %s✓%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '  %s!%s %s\n' "$c_warn" "$c_off" "$*" >&2; }
die()  { printf '%s✗ %s%s\n' "$c_err" "$*" "$c_off" >&2; exit 1; }

# run: ejecuta, o sólo muestra en --dry-run.
run() {
    if [[ ${DRY_RUN:-0} == 1 ]]; then printf '    [dry-run] %s\n' "$*"; else "$@"; fi
}

# ask "pregunta" [default s|n] -> 0 si sí. Con --yes responde el default sin preguntar.
ask() {
    local q=$1 def=${2:-n} r
    if [[ ${ASSUME_YES:-0} == 1 ]]; then [[ $def == s ]]; return; fi
    read -r -p "  ? $q [$( [[ $def == s ]] && echo S/n || echo s/N )] " r || true
    r=${r:-$def}; [[ ${r,,} == s* || ${r,,} == y* ]]
}

# Paquetes de una lista (packages/<x>.txt), sin comentarios ni vacíos.
pkg_list() { grep -vE '^\s*(#|$)' "$1" | awk '{print $1}'; }

# Instala con paru sólo lo que exista en repos/AUR; lo que no, se avisa y se salta.
install_pkgs() {
    local file=$1 have=() missing=() p
    mapfile -t all < <(pkg_list "$file")
    for p in "${all[@]}"; do
        if pacman -Qq "$p" &>/dev/null; then continue; fi
        if paru -Si "$p" &>/dev/null; then have+=("$p"); else missing+=("$p"); fi
    done
    ((${#missing[@]})) && warn "no encontrados (se saltan): ${missing[*]}"
    if ((${#have[@]})); then
        run paru -S --needed --noconfirm "${have[@]}"
        ok "$(basename "$file"): ${#have[@]} paquetes"
    else
        ok "$(basename "$file"): todo instalado"
    fi
}

is_nvidia() { [[ -e /proc/driver/nvidia/version ]] || lspci 2>/dev/null | grep -qi 'vga.*nvidia'; }

# pacman deja /var/lib/pacman/db.lck mientras trabaja. En un sistema recién
# iniciado suele haber otro pacman (actualizador automático): se espera hasta 3 min.
# Si el bloqueo quedó huérfano (sin pacman corriendo), se explica cómo quitarlo.
wait_pacman_lock() {
    local lock=/var/lib/pacman/db.lck i
    [[ -e $lock ]] || return 0
    for i in $(seq 90); do
        if ! pgrep -x 'pacman|paru|yay|makepkg|pamac|packagekitd' >/dev/null; then
            [[ -e $lock ]] || return 0
            warn "pacman está bloqueado ($lock) pero no hay ningún pacman corriendo:"
            warn "es un bloqueo huérfano. Quítalo y vuelve a correr el instalador:"
            warn "    sudo rm $lock"
            die "base de datos de pacman bloqueada"
        fi
        (( i == 1 )) && warn "otro programa está usando pacman (¿actualizaciones automáticas?); espero a que termine…"
        sleep 2
        [[ -e $lock ]] || { ok "pacman libre"; return 0; }
    done
    die "pacman sigue ocupado tras 3 minutos; espera a que termine y vuelve a correr"
}
