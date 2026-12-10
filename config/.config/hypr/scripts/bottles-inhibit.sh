#!/bin/bash
# Mantiene un inhibidor de idle mientras corre un .exe de Wine/Bottles.
# ponytail: polling cada 15s + lista negra de servicios internos de Wine.
# Si algun juego arranca procesos raros, agregalos a IGNORE.

IGNORE='services\.exe|winedevice\.exe|plugplay\.exe|explorer\.exe|rpcss\.exe|svchost\.exe|wineboot\.exe|conhost\.exe|start\.exe|tabtip\.exe|winemenubuilder\.exe'

# Filtra en bash, no con grep externo: un grep en el pipeline llevaria el patron
# en su propia cmdline y se auto-detectaria como ".exe corriendo".
busy() {
    local line
    while read -r _ line; do
        [[ $line =~ $IGNORE ]] || return 0
    done < <(pgrep -a -f '\.exe')
    return 1
}

pid=
trap '[[ -n $pid ]] && kill "$pid"' EXIT

while :; do
    if busy; then
        if [[ -z $pid ]]; then
            systemd-inhibit --what=idle --who=Bottles --why='Bottle corriendo' \
                sleep infinity &
            pid=$!
        fi
    elif [[ -n $pid ]]; then
        kill "$pid"
        pid=
    fi
    sleep 15
done
