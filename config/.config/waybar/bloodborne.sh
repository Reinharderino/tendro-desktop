#!/usr/bin/env bash
# Descarga los modelos de ollama (~4 GB de VRAM) antes de lanzar bbport.
# El servicio sigue activo: si algo le pide un modelo mientras se juega, lo vuelve a cargar.
"$HOME/.config/waybar/ollama-ctl.sh" unload
exec "$HOME/Games/bbport/0.5-pre3/Bloodborne-bbport-x86_64.AppImage" "$@"
