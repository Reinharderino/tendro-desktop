#!/usr/bin/env bash
# Prueba el instalador en la VM antes de subir cambios.
#   1. Vuelve la VM al snapshot "limpia" (CachyOS recién instalado, con GNOME).
#   2. Empaqueta tu copia LOCAL de tendro-desktop (con lo que no has subido).
#   3. La sirve por HTTP solo para la VM y abre la consola.
#   4. Dentro de la VM, en una terminal:   curl -s 10.0.2.2:8765/t | bash
#      (10.0.2.2 es tu equipo visto desde la VM; nada sale a la red.)
# Uso: tools/test-vm.sh [opciones de install.sh]   p. ej.  tools/test-vm.sh --yes
set -euo pipefail

NAME="${VM_NAME:-tendro-test}"
SNAP="${VM_SNAP:-limpia}"
PORT="${PORT:-8765}"
CONN="qemu:///session"
REPO="$(cd "$(dirname "$0")/.." && pwd)"

say() { printf '\033[1;36m» %s\033[0m\n' "$*"; }
die() { printf '\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

virsh -c "$CONN" snapshot-info "$NAME" "$SNAP" &>/dev/null \
    || die "no existe el snapshot '$SNAP' de '$NAME' (créalo con la VM recién instalada y apagada:
   virsh -c $CONN snapshot-create-as $NAME $SNAP)"

say "Volviendo '$NAME' al snapshot '$SNAP'…"
virsh -c "$CONN" destroy "$NAME" &>/dev/null || true
virsh -c "$CONN" snapshot-revert "$NAME" "$SNAP"
virsh -c "$CONN" start "$NAME" >/dev/null

say "Empaquetando tu copia local ($(git -C "$REPO" rev-parse --short HEAD)$(git -C "$REPO" diff --quiet HEAD || echo ' + cambios sin commit'))…"
SERVE=$(mktemp -d)
trap 'kill "${HTTP_PID:-0}" 2>/dev/null; rm -rf "$SERVE"' EXIT
git -C "$REPO" ls-files -co --exclude-standard -z \
    | tar -C "$REPO" --null -T - -czf "$SERVE/tendro-desktop.tar.gz"
# Sin opciones, printf '%q ' igual imprime '' y install.sh lo tomaría como argumento.
ARGS=""
(( $# )) && ARGS=$(printf '%q ' "$@")
cat > "$SERVE/t" <<BOOT
#!/usr/bin/env bash
# Lo baja y lo corre la VM: instala la copia local de tendro-desktop.
set -e
D="\$HOME/.local/share/tendro/tendro-desktop"
rm -rf "\$D" && mkdir -p "\$D"
curl -fsS http://10.0.2.2:$PORT/tendro-desktop.tar.gz | tar -xz -C "\$D"
# </dev/tty: con "curl | bash" la entrada es el pipe y las preguntas no leerían nada.
cd "\$D" && exec ./install.sh $ARGS </dev/tty
BOOT

# Solo en loopback: la VM (red de usuario) llega a él como 10.0.2.2; la LAN no.
LOG="${XDG_STATE_HOME:-$HOME/.local/state}/tendro-desktop/test-vm-http.log"
mkdir -p "$(dirname "$LOG")"
PY=$(command -v python3 || command -v python) || die "falta python3 para servir la copia a la VM"
( cd "$SERVE" && exec "$PY" -m http.server "$PORT" --bind 127.0.0.1 ) >"$LOG" 2>&1 &
HTTP_PID=$!
# Que responda de verdad (no basta con que el proceso exista).
for _ in $(seq 20); do
    curl -fs "http://127.0.0.1:$PORT/t" >/dev/null && break
    kill -0 "$HTTP_PID" 2>/dev/null || break
    sleep 0.25
done
curl -fs "http://127.0.0.1:$PORT/t" >/dev/null || {
    echo "--- $LOG:"; tail -15 "$LOG"
    die "el servidor no responde en el puerto $PORT (si está ocupado: PORT=8766 $0)"
}
say "Servidor listo: http://127.0.0.1:$PORT (la VM lo ve como 10.0.2.2:$PORT) · log: $LOG"

virt-manager -c "$CONN" --show-domain-console "$NAME" &>/dev/null &
cat <<MSG

Dentro de la VM, abre una terminal y corre:

    curl -s 10.0.2.2:$PORT/t | bash

Revisa: avisos del instalador, primer arranque (terminal de plugins), monitores
(dos pantallas virtuales), temas, TendroSettings. Para volver a empezar, corre
este script de nuevo: vuelve a '$SNAP' y descarta todo lo de la prueba.

MSG
read -rp "Enter para cerrar el servidor (la VM sigue abierta)… " _
