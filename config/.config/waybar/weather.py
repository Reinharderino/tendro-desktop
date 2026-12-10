#!/usr/bin/env python3
"""Módulo waybar: clima de wttr.in (JSON j1) -> {text, tooltip} para el dock.
Barra: emoji + temp actual. Tooltip: ahora + pronóstico 3 días (Pango markup).
Ubicación: ~/.config/weather-location, línea 1 ciudad o "lat,lon", línea 2
(opcional) el nombre a mostrar en vez del de wttr.in (fuera de dotfiles
a propósito, el repo es público). Sin ese archivo, wttr.in adivina por IP."""
import json, os, sys, html, urllib.request
from datetime import datetime

try:
    CITY, NAME = (open(os.path.expanduser("~/.config/weather-location")).read().splitlines() + ["", ""])[:2]
except OSError:
    CITY, NAME = "", ""  # auto por IP
ACCENT = "#7a9e4b"  # acento Freeride

# WWO weatherCode -> emoji (agrupado; fallback ⛅)
EMOJI = {
    "113": "☀️",
    "116": "⛅", "119": "☁️", "122": "☁️",
    "143": "🌫️", "248": "🌫️", "260": "🌫️",
    "176": "🌦️", "263": "🌦️", "266": "🌦️", "281": "🌦️", "284": "🌦️",
    "293": "🌦️", "296": "🌦️", "353": "🌦️",
    "299": "🌧️", "302": "🌧️", "305": "🌧️", "308": "🌧️", "311": "🌧️",
    "314": "🌧️", "356": "🌧️", "359": "🌧️",
    "179": "🌨️", "182": "🌨️", "185": "🌨️", "317": "🌨️", "320": "🌨️",
    "323": "🌨️", "326": "🌨️", "350": "🌨️", "362": "🌨️", "365": "🌨️",
    "368": "🌨️", "374": "🌨️", "377": "🌨️",
    "227": "❄️", "230": "❄️", "329": "❄️", "332": "❄️", "335": "❄️",
    "338": "❄️", "371": "❄️",
    "200": "⛈️", "386": "⛈️", "389": "⛈️", "392": "⛈️", "395": "⛈️",
}
DIAS = ["Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"]


def emoji(code):
    return EMOJI.get(str(code), "⛅")


def out(text, tooltip):
    print(json.dumps({"text": text, "tooltip": tooltip}))


try:
    url = f"https://wttr.in/{CITY}?format=j1&lang=es"
    req = urllib.request.Request(url, headers={"User-Agent": "curl/8", "Accept-Language": "es"})
    d = json.load(urllib.request.urlopen(req, timeout=10))

    cur = d["current_condition"][0]
    area = NAME.strip() or d["nearest_area"][0]["areaName"][0]["value"]
    t = cur["temp_C"]
    feels = cur["FeelsLikeC"]
    desc = html.escape(cur["lang_es"][0]["value"] if cur.get("lang_es") else cur["weatherDesc"][0]["value"])
    hum = cur["humidity"]
    wind = cur["windspeedKmph"]
    wdir = cur["winddir16Point"].replace("W", "O")  # N/S/E/O
    ecur = emoji(cur["weatherCode"])

    lines = [
        f"<span color='{ACCENT}'><b>{html.escape(area)}</b></span>  {desc}",
        f"Ahora {t}° (ST {feels}°)   💧 {hum}%   🌬 {wind} km/h {wdir}",
        "<tt>",
    ]
    for i, day in enumerate(d["weather"][:3]):
        dt = datetime.strptime(day["date"], "%Y-%m-%d")
        label = "Hoy" if i == 0 else DIAS[dt.weekday()]
        noon = day["hourly"][4] if len(day["hourly"]) > 4 else day["hourly"][-1]
        lines.append(f"{label:<4} {emoji(noon['weatherCode'])}  {day['maxtempC']:>3}° / {day['mintempC']:>3}°")
    lines.append("</tt>")

    out(f"{ecur} {t}°", "\n".join(lines))
except Exception as e:
    out("⛅ –", f"clima no disponible\n{html.escape(str(e))}")
