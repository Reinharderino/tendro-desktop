#!/usr/bin/env bash
# Pin de llama.cpp (Qwen3-Coder-30B) en el dock: estado y toggle del servicio de usuario.
# Uso: llama-ctl.sh status|toggle
# Servicio --user: no pide contraseña, a diferencia de ollama-ctl.sh.
refresh() { pkill -RTMIN+10 waybar; }
unit=llama-coder.service
healthy() { curl -sf -m 1 http://127.0.0.1:8089/health >/dev/null; }

case "$1" in
  status)
    if ! systemctl --user is-active -q $unit; then
      echo '{"text":"󰅩","class":"off","tooltip":"Qwen3-Coder 30B: detenido\nClick: iniciar (descarga modelos de ollama)"}'
    elif ! healthy; then
      echo '{"text":"󰅩","class":"loading","tooltip":"Qwen3-Coder 30B: cargando…"}'
    else
      echo '{"text":"󰅩","class":"on","tooltip":"Qwen3-Coder 30B: activo en :8089\nClick: detener y liberar VRAM"}'
    fi ;;
  toggle)
    if systemctl --user is-active -q $unit; then
      systemctl --user stop $unit && notify-send -i dialog-information Qwen3-Coder "Servicio detenido"
    else
      systemctl --user start $unit; refresh
      # La carga tarda ~10-20 s; refresca de nuevo al quedar listo.
      for _ in $(seq 90); do healthy && break; systemctl --user is-active -q $unit || break; sleep 2; done
      if healthy; then notify-send -i dialog-information Qwen3-Coder "Listo en :8089"
      else notify-send -u critical Qwen3-Coder "No arrancó: journalctl --user -u $unit"; fi
    fi ;;
esac
if [ "$1" != status ]; then refresh; fi
