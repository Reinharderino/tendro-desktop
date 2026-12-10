#!/usr/bin/env bash
# nanobot WebUI desde el dock, en dos modos:
#   rapido (default): Qwen3-4B instruct en ollama, entero en la GPU. Consultas cortas y agente de la compu.
#   codigo:           Qwen3-Coder-30B en llama-coder (:8089). Lento (MoE en RAM) pero bueno en código.
# No caben los dos en 8 GB de VRAM: cada modo levanta solo su backend y lo apaga al cerrar la ventana.
# /model dentro de la UI cambia el preset, pero solo sirve si el backend de ese preset está arriba.
# Chrome con perfil propio: así el proceso bloquea hasta que se cierra la ventana, en vez de
# delegar en la instancia de Chrome que ya esté abierta y volver al toque.
MODE="${1:-rapido}"
NB="$HOME/.local/bin/nanobot"
CFG="$HOME/.nanobot/config.json"
UNIT=llama-coder.service
FAST_MODEL=qwen3-4b-instruct-16k
PROFILE="$HOME/.local/share/nanobot-webui-chrome"
say() { notify-send -a nanobot "nanobot ($MODE)" "$1"; }
refresh() { pkill -RTMIN+10 waybar; }
healthy() { curl -sf -m 1 http://127.0.0.1:8089/health >/dev/null; }

case "$MODE" in rapido|codigo) ;; *) echo "uso: $0 [rapido|codigo]" >&2; exit 2 ;; esac

# Una sola instancia: un segundo click mientras está abierta no hace nada.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/nanobot-dock.lock"
flock -n 9 || { say "Ya está abierto. Ciérralo para cambiar de modo."; exit 0; }

# Preset activo del gateway: null = default (30B), "rapido" = 4B. Se lee al arrancar el gateway.
preset=null; [ "$MODE" = rapido ] && preset='"rapido"'
tmp=$(mktemp "$CFG.XXXX") && jq ".agents.defaults.modelPreset = $preset" "$CFG" >"$tmp" \
    && chmod 600 "$tmp" && mv "$tmp" "$CFG" || { rm -f "$tmp"; say "No pude escribir $CFG"; exit 1; }
"$NB" gateway stop >/dev/null 2>&1   # por si quedó uno de otra sesión con el preset viejo

cleanup() {
    "$NB" gateway stop >/dev/null 2>&1
    if [ "$MODE" = codigo ]; then systemctl --user stop $UNIT; refresh
    else ollama stop $FAST_MODEL >/dev/null 2>&1; fi
}
trap cleanup EXIT

if [ "$MODE" = codigo ]; then
    if ! healthy; then
        say "Cargando Qwen3-Coder 30B…"
        systemctl --user start $UNIT; refresh
        for _ in $(seq 90); do healthy && break; systemctl --user is-active -q $UNIT || break; sleep 2; done
        healthy || { say "llama-coder no arrancó: journalctl --user -u $UNIT"; exit 1; }
        refresh
    fi
else
    # El 30B ocupa casi toda la VRAM: con él arriba el 4B corre en CPU y es más lento que el 30B.
    systemctl --user is-active -q $UNIT && { systemctl --user stop $UNIT; refresh; }
    curl -sf -m 2 http://127.0.0.1:11434/api/version >/dev/null || { say "ollama no está corriendo."; exit 1; }
    # Precarga en segundo plano mientras levanta el gateway.
    curl -s -m 120 http://127.0.0.1:11434/api/generate -d "{\"model\":\"$FAST_MODEL\",\"keep_alive\":\"30m\"}" >/dev/null &
fi

# El link trae el bootstrapSecret que inicia sesión en la UI; se pide de nuevo en cada arranque.
url=$("$NB" webui --detach --no-open -y 2>&1 | grep -o 'http://127.0.0.1:[0-9]*/#/?bootstrapSecret=[^[:space:]]*')
[ -n "$url" ] || { say "El gateway no levantó: nanobot gateway logs"; exit 1; }

google-chrome-stable --user-data-dir="$PROFILE" --app="$url" >/dev/null 2>&1
