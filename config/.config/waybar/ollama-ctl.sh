#!/usr/bin/env bash
# Pin de ollama en el dock: estado de VRAM y control del servicio.
# Uso: ollama-ctl.sh status|unload|stop|start
# stop/start piden contraseña vía polkit (pkexec); unload no necesita root.
refresh() { pkill -RTMIN+9 waybar; }
loaded() { ollama ps 2>/dev/null | awk 'NR>1 {print $1}'; }

case "$1" in
  status)
    if ! systemctl is-active -q ollama; then
      echo '{"text":"󰚩","class":"off","tooltip":"Ollama: servicio detenido"}'
    elif [ -z "$(loaded)" ]; then
      echo '{"text":"󰚩","class":"idle","tooltip":"Ollama: activo, sin modelos en VRAM"}'
    else
      tip=$(ollama ps | awk 'NR>1 {printf "%s %s %s\\n", $1, $3, $4}')
      echo "{\"text\":\"󰚩\",\"class\":\"loaded\",\"tooltip\":\"Ollama en VRAM:\\n${tip%\\n}\"}"
    fi ;;
  unload) for m in $(loaded); do ollama stop "$m"; done
          notify-send -i dialog-information Ollama "Modelos descargados de la VRAM" ;;
  stop)   pkexec systemctl stop ollama && notify-send Ollama "Servicio detenido" ;;
  start)  pkexec systemctl start ollama && notify-send Ollama "Servicio iniciado" ;;
esac
if [ "$1" != status ]; then refresh; fi
