#!/usr/bin/env bash
# Datos del panel Inicio (HomePanel.qml), una línea por elemento, separadas por TAB:
#   place   <ruta>  <cantidad>        carpetas principales que existen
#   game    <.desktop>  <nombre>  <icono>   accesos de ~/Escritorio
#   recent  <ruta>  <fecha ISO>       últimos documentos abiertos dentro de ~ que existen.
#           Sin audio ni video y nada fuera de ~: el panel puede quedar a la vista
#           (pantalla compartida) y no debe exponer contenido multimedia.
#   loose   <ruta>                    archivos sueltos en ~ (no ocultos)
#   hidden  <nombre>                  lo que empieza con . en ~
# Sin Python: corre en cada apertura del panel y tarda milisegundos.
set -u
cd "$HOME" || exit 1

for d in "$(xdg-user-dir DOCUMENTS)" "$(xdg-user-dir DOWNLOAD)" "$(xdg-user-dir PICTURES)" \
         "$(xdg-user-dir MUSIC)" "$(xdg-user-dir VIDEOS)" "$HOME/Proyectos" "$HOME/dev" "$HOME/Games"; do
    [[ -d $d && $d != "$HOME" ]] || continue
    printf 'place\t%s\t%s\n' "$d" "$(find "$d" -mindepth 1 -maxdepth 1 -not -name '.*' 2>/dev/null | wc -l)"
done

DESK=$(xdg-user-dir DESKTOP)
for f in "$DESK"/*.desktop; do
    [[ -f $f ]] || continue
    name=$(grep -m1 '^Name=' "$f" | cut -d= -f2-)
    icon=$(grep -m1 '^Icon=' "$f" | cut -d= -f2-)
    printf 'game\t%s\t%s\t%s\n' "$f" "${name:-$(basename "$f" .desktop)}" "$icon"
done

# recently-used.xbel: href + modified; más nuevo primero, %XX decodificado acá.
XBEL="$HOME/.local/share/recently-used.xbel"
if [[ -f $XBEL ]]; then
    grep -o "<bookmark href=\"file://$HOME/[^\"]*\" added=\"[^\"]*\" modified=\"[^\"]*\"" "$XBEL" \
        | sed -E 's|<bookmark href="file://([^"]*)" added="[^"]*" modified="([^"]*)"|\2\t\1|' \
        | grep -viE '\.(mp3|flac|ogg|opus|m4a|wav|aac|mp4|mkv|webm|avi|mov|wmv|m4v|flv|ts)$' \
        | sort -r | awk -F'\t' '!seen[$2]++' | head -40 \
        | while IFS=$'\t' read -r when path; do
              decoded=$(printf '%b' "${path//%/\\x}")
              [[ -e $decoded ]] && printf 'recent\t%s\t%s\n' "$decoded" "$when"
          done | head -8
fi

find "$HOME" -mindepth 1 -maxdepth 1 -type f -not -name '.*' -printf 'loose\t%p\n' | sort
find "$HOME" -mindepth 1 -maxdepth 1 -name '.*' -printf 'hidden\t%f\n' | sort
