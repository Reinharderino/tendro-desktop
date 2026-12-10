#!/usr/bin/env bash
# Archthrones (mod de DS3) desde la copia aislada en ~/Games/ds3-archthrones.
# La instalación de Steam en /mnt/steam queda vanilla para la cuenta compartida.
# Fuerza Steam en modo sin conexión antes de lanzar (sin Steam online el juego no
# puede autenticarse contra los servers de FromSoft) y al salir lo deja como estaba.
# La descarga propia del mod va por HTTP desde su dll: no depende del modo de Steam.
G="$HOME/Games/ds3-archthrones"
STEAM="$HOME/.local/share/Steam"
VDF="$STEAM/config/loginusers.vdf"
# Proton 7.0-6 (lo pide el readme): con GE-Proton10 DS3 crashea a los ~16 s (write a 0x90000020).
PROTON="/mnt/steam/SteamLibrary/steamapps/common/Proton 7.0/proton"

say() { notify-send -a "Archthrones" "Archthrones" "$1"; }

# Steam reescribe loginusers.vdf al cerrarse: editarlo solo con Steam apagado.
restart_steam() {
    if pgrep -x steam >/dev/null; then
        steam -shutdown >/dev/null 2>&1
        for _ in $(seq 60); do pgrep -x steam >/dev/null || break; sleep 1; done
        if pgrep -x steam >/dev/null; then say "Steam no se cerró, no lanzo nada."; exit 1; fi
    fi
    sed -i -E "s/(\"WantsOfflineMode\"[[:space:]]*)\"[01]\"/\1\"$1\"/; s/(\"SkipOfflineModeWarning\"[[:space:]]*)\"[01]\"/\1\"1\"/" "$VDF"
    setsid steam -silent >/dev/null 2>&1 &
    # ponytail: espera fija tras ver steamwebhelper; subir el sleep si el juego arranca antes que Steam
    for _ in $(seq 60); do pgrep -f steamwebhelper >/dev/null && break; sleep 1; done
    sleep 10
}

was_online=0
if ! grep -q '"WantsOfflineMode"[[:space:]]*"1"' "$VDF" || ! pgrep -x steam >/dev/null; then
    grep -q '"WantsOfflineMode"[[:space:]]*"1"' "$VDF" || was_online=1
    say "Pasando Steam a modo sin conexión…"
    restart_steam 1
fi
grep -q '"WantsOfflineMode"[[:space:]]*"1"' "$VDF" || { say "Steam no quedó offline, no lanzo nada."; exit 1; }

export STEAM_COMPAT_CLIENT_INSTALL_PATH="$STEAM"
export STEAM_COMPAT_DATA_PATH="$HOME/Games/ds3-archthrones-prefix7"
export SteamAppId=374320 SteamGameId=374320
export WINEDLLOVERRIDES="dinput8=n,b"
mkdir -p "$STEAM_COMPAT_DATA_PATH"
# gamemode: governor performance mientras corre (default powersave). MangoHud con log para medir caídas de FPS.
# vkBasalt: nitidez CAS (gamescope crashea con NVIDIA: vkImportSemaphoreFdKHR failed).
export ENABLE_VKBASALT=1 VKBASALT_CONFIG_FILE="$G/vkBasalt.conf"
export MANGOHUD_CONFIG="fps,frametime,cpu_stats,core_load,gpu_stats,vram,autostart_log=1,output_folder=$HOME/Games/ds3-mangohud"
mkdir -p "$HOME/Games/ds3-mangohud"
cd "$G" && gamemoderun mangohud "$PROTON" waitforexitandrun "$G/DarkSoulsIII.exe"

if [ "$was_online" = 1 ]; then
    say "Juego cerrado. Devolviendo Steam a modo online…"
    restart_steam 0
fi
