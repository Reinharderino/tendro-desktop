#!/usr/bin/env python3
"""Paleta de 7 tokens derivada del wallpaper -> settings/dynamic.json.

La leen Tokens.qml (Quickshell) y hyprland.lua (borde activo) SOLO cuando
shell.json trae `color: dynamic` (shell-mode.sh color dynamic). No toca
theme.css ni themes.json: el tema sigue siendo la fuente de todo lo demás
(terminal, GTK, Qt), y volver es `shell-mode.sh color theme`.

Uso: wallpaper-palette.py           genera desde wallpaper.json
     wallpaper-palette.py --check   autochequeo, no escribe nada
     wallpaper-palette.py --preview IMG   paleta de IMG por stdout, no escribe
                                           (la usa el selector de wallpaper)

ponytail: histograma de tono con Pillow, no Material You. Si los acentos salen
pobres, la palanca es matugen (`sudo pacman -S matugen`) y mapear su JSON acá.
ponytail: un solo wallpaper manda (el primer monitor de wallpaper.json).
"""
import colorsys
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

SETTINGS = Path.home() / ".config/hypr/settings"
GRAY = 0.08  # saturación×valor media bajo la cual el wallpaper cuenta como gris


def hx(h, s, l):
    r, g, b = colorsys.hls_to_rgb(h % 1, l, s)
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


def lum(c):
    ch = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    ch = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in ch]
    return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]


def contrast(a, b):
    hi, lo = sorted((lum(a), lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def hues(img):
    """(tono principal, tono secundario, colorido medio). Tonos en 0..1 o None."""
    raw = img.convert("RGB").resize((64, 64)).tobytes()
    px = list(zip(raw[0::3], raw[1::3], raw[2::3]))
    bins = [0.0] * 36
    total = 0.0
    for r, g, b in px:
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        w = s * v
        bins[int(h * 36) % 36] += w
        total += w
    colorful = total / len(px)
    if colorful < GRAY:
        return None, None, colorful
    top = max(range(36), key=bins.__getitem__)
    # Secundario: el mejor bin a 60° o más del principal, si pesa de verdad.
    far = [i for i in range(36) if min((i - top) % 36, (top - i) % 36) >= 6]
    sec = max(far, key=bins.__getitem__)
    h1 = (top + 0.5) / 36
    h2 = (sec + 0.5) / 36 if bins[sec] > 0.15 * bins[top] else h1 + 150 / 360
    return h1, h2, colorful


def accent(h, s, l, surface, dark):
    """Mueve la luminosidad hasta 3:1 contra la superficie (mínimo de UI)."""
    c = hx(h, s, l)
    while contrast(c, surface) < 3 and 0.05 < l < 0.95:
        l += 0.03 if dark else -0.03
        c = hx(h, s, l)
    return c


def palette(img, base):
    """base = paleta del tema activo: define claro/oscuro y presta los acentos
    cuando el wallpaper es gris (un manga en blanco y negro no tiene tono)."""
    dark = lum(base["bg"]) < 0.5
    h1, h2, _ = hues(img)
    gray = h1 is None
    h = 0 if gray else h1
    s = 0 if gray else 1
    if dark:
        p = {"bg": hx(h, 0.30 * s, 0.06), "surface": hx(h, 0.28 * s, 0.11),
             "text": hx(h, 0.25 * s, 0.93), "text_muted": hx(h, 0.12 * s, 0.62),
             "border": hx(h, 0.30 * s, 0.04)}
    else:
        p = {"bg": hx(h, 0.25 * s, 0.94), "surface": hx(h, 0.20 * s, 0.99),
             "text": hx(h, 0.25 * s, 0.10), "text_muted": hx(h, 0.10 * s, 0.40),
             "border": hx(h, 0.25 * s, 0.10)}
    if gray:
        p["accent"], p["accent2"] = base["accent"], base["accent2"]
    else:
        p["accent"] = accent(h1, 0.85, 0.60 if dark else 0.40, p["surface"], dark)
        p["accent2"] = accent(h2, 0.80, 0.58 if dark else 0.42, p["surface"], dark)
    return p


def active_base():
    t = json.loads((SETTINGS / "themes.json").read_text())
    base = t.get("themes", {}).get(t.get("active", ""))
    if base:
        return base
    # freeride no está en themes.json: su paleta clara de respaldo.
    return {"bg": "#f2f4f5", "accent": "#7a9e4b", "accent2": "#d93c05"}


def check():
    dark = {"bg": "#0a1416", "accent": "#ff6b1a", "accent2": "#17c2a4"}
    light = {"bg": "#eef1f3", "accent": "#1a63bd", "accent2": "#d93c05"}
    for rgb in [(200, 30, 30), (20, 60, 220), (240, 220, 40), (30, 30, 30), (128, 128, 128)]:
        img = Image.new("RGB", (8, 8), rgb)
        for base in (dark, light):
            p = palette(img, base)
            assert contrast(p["text"], p["bg"]) >= 7, (rgb, p)
            assert contrast(p["text"], p["surface"]) >= 7, (rgb, p)
            assert contrast(p["text_muted"], p["surface"]) >= 4.5, (rgb, p)
            if rgb[0] != rgb[1]:  # con color: acentos propios y legibles
                assert contrast(p["accent"], p["surface"]) >= 3, (rgb, p)
                assert contrast(p["accent2"], p["surface"]) >= 3, (rgb, p)
            else:                 # gris: acentos del tema
                assert p["accent"] == base["accent"], (rgb, p)
    # Azul debe dar un acento azul, no otro tono.
    p = palette(Image.new("RGB", (8, 8), (20, 60, 220)), dark)
    r, g, b = (int(p["accent"][i:i + 2], 16) for i in (1, 3, 5))
    assert b > r and b > g, p
    print("OK")


def main():
    if "--check" in sys.argv:
        return check()
    if "--preview" in sys.argv:
        img = sys.argv[sys.argv.index("--preview") + 1]
        print(json.dumps(palette(Image.open(img), active_base())))
        return
    mons = json.loads((SETTINGS / "wallpaper.json").read_text()).get("monitors", {})
    path = next((m["path"] for m in mons.values() if not m.get("animated")), None)
    if not path:
        sys.exit("wallpaper-palette: no hay wallpaper estático en wallpaper.json")
    p = palette(Image.open(path), active_base())
    p["source"] = path
    (SETTINGS / "dynamic.json").write_text(json.dumps(p, indent=2, ensure_ascii=False) + "\n")
    # Yazi sigue la misma paleta; best-effort, un fallo acá no invalida la paleta.
    subprocess.run([str(Path(__file__).with_name("yazi-theme.sh"))], stdout=subprocess.DEVNULL, check=False)
    print(json.dumps(p, ensure_ascii=False))


if __name__ == "__main__":
    main()
