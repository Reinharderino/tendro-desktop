#!/usr/bin/env python3
"""Paleta Qt de qt6ct desde los tokens del tema.

Uso: qt-palette.py <bg> <surface> <text> <text_muted> <accent> [nombre]
Lo llama yazi-theme.sh, que resuelve los tokens del tema fijo o del dinámico;
theme.sh apunta qt6ct.conf a este archivo. Las apps Qt abiertas (Dolphin, Kate,
Okular...) toman la paleta nueva al reabrirse.
"""
import sys
from pathlib import Path

bg, surface, text, muted, accent = sys.argv[1:6]
theme = sys.argv[6] if len(sys.argv) > 6 else "?"
home = Path.home()


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def hexs(t):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(c))) for c in t)


def lum(h):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


# Escalar el RGB es la aproximación barata a lighter()/darker() de Qt. Los
# factores salen de medir la paleta que ya estaba escrita a mano para Park Rat.
def scale(h, k):
    return hexs(tuple(c * k for c in rgb(h)))


def mix(a, b, t):
    return hexs(tuple(x * (1 - t) + y * t for x, y in zip(rgb(a), rgb(b))))


# Orden de roles Qt6 (21): WindowText, Button, Light, Midlight, Dark, Mid, Text,
# BrightText, ButtonText, Base, Window, Shadow, Highlight, HighlightedText, Link,
# LinkVisited, AlternateBase, NoRole, ToolTipBase, ToolTipText, PlaceholderText.
button = surface
light, midlight = scale(button, 1.5), scale(button, 1.25)
darker, mid = scale(button, 0.45), scale(button, 0.75)
# El texto sobre el acento se elige por luminancia: con acentos claros (lima de
# Park Rat, ámbar de Kilroy) el blanco queda ilegible.
hl_text = "#000000" if lum(accent) > 0.35 else "#ffffff"
visited = mix(accent, bg, 0.35)
# Highlight de ventana sin foco / deshabilitada: acento lavado contra el fondo.
# Con `midlight` se rompía en los temas claros — sobre una surface #ffffff los
# lighter() clampean a blanco y la selección quedaba blanco sobre blanco.
soft_hl = mix(accent, bg, 0.6)

active = [text, button, light, midlight, darker, mid, text, accent, text, bg, bg,
          "#000000", accent, hl_text, accent, visited, surface, bg, surface, text]
# El rol deshabilitado va a text_muted, NO a un gris más oscuro: Qt pinta con él
# los encabezados de sección de Dolphin y tienen que seguir legibles.
disabled = [muted, surface, light, midlight, darker, mid, muted, text, muted,
            surface, surface, "#000000", soft_hl, muted, muted, muted, surface,
            bg, surface, text]
inactive = [text, button, light, midlight, darker, mid, text, accent, text, bg,
            bg, "#000000", soft_hl, text, accent, visited, surface, bg, surface, text]

placeholder = "#b0" + muted.lstrip("#")


def row(colors):
    return ", ".join(["#ff" + c.lstrip("#") for c in colors] + [placeholder])


qt6 = home / ".config/qt6ct/colors/hyprajustes.conf"
qt6.parent.mkdir(parents=True, exist_ok=True)
qt6.write_text(
    f"; Paleta Qt · generada por qt-palette.py. Tema: {theme}\n"
    f"; bg {bg} · surface {surface} · text {text} · muted {muted} · accent {accent}\n"
    "; No editar a mano: se regenera con el tema y con el wallpaper dinámico.\n"
    "[ColorScheme]\n"
    f"active_colors={row(active)}\n"
    f"disabled_colors={row(disabled)}\n"
    f"inactive_colors={row(inactive)}\n"
)

