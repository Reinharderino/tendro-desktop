#!/usr/bin/env python3
"""Genera el tema de GRUB a partir de la paleta del rice (settings/themes.json).

Uso (como root):  grub-theme.py [nombre-de-tema]   # sin argumento usa el activo
Escribe /boot/grub/themes/rice/. No toca /etc/default/grub ni regenera grub.cfg:
eso se hace una vez a mano (GRUB_THEME apunta a esta carpeta, no cambia).
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

THEMES_JSON = Path("@HOME@/.config/hypr/settings/themes.json")
OUT = Path("/boot/grub/themes/rice")
FONT_DIR = Path("/usr/share/fonts/TTF")
# Medidas en px para 3440x1440: la GOP arranca el ultrawide en nativo (videoinfo).
FONTS = {  # (archivo, tamaño) -> el nombre real lo leemos del .pf2
    "title": ("MonaSansDisplayCondensed-Black.ttf", 150),
    "item": ("MonaSansDisplayCondensed-Bold.ttf", 54),
    "small": ("MonaSansDisplayCondensed-Medium.ttf", 38),
}
TITLE = "CachyOS Tendro"
EDGE = 50   # grosor de las piezas nine-slice: borde + padding interno
LINE = 4    # borde duro del rice
SHADOW = 18  # sombra dura desplazada
PAD = 24    # aire entre texto y borde del resaltado
W, H = 1240, 650  # caja del menú, centrada


def rgb(hex_):
    return tuple(int(hex_[i:i + 2], 16) for i in (1, 3, 5))


def png(path, w, h, fill):
    Image.new("RGB", (w, h), rgb(fill)).save(path)


def box(prefix, fill, border, shadow=0):
    """Las 9 piezas que GRUB estira para dibujar una caja (menu_*.png, etc.).
    La sombra va dentro de las piezas e/s: una imagen aparte quedaría encima del menú."""
    n = 2 * EDGE + 1
    img = Image.new("RGBA", (n + shadow, n + shadow), (0, 0, 0, 0))
    if shadow:
        img.paste(rgb(border), (shadow, shadow, n + shadow, n + shadow))
    img.paste(rgb(border), (0, 0, n, n))
    img.paste(rgb(fill), (LINE, LINE, n - LINE, n - LINE))
    cols = {"w": (0, EDGE), "": (EDGE, EDGE + 1), "e": (EDGE + 1, n + shadow)}
    rows = {"n": (0, EDGE), "": (EDGE, EDGE + 1), "s": (EDGE + 1, n + shadow)}
    for r, (y0, y1) in rows.items():
        for c, (x0, x1) in cols.items():
            img.crop((x0, y0, x1, y1)).save(OUT / f"{prefix}_{r + c or 'c'}.png")


def pf2(key):
    ttf, size = FONTS[key]
    dst = OUT / f"{key}.pf2"
    subprocess.run(["grub-mkfont", "-s", str(size), "-o", dst, FONT_DIR / ttf], check=True, stderr=subprocess.DEVNULL)  # avisos de features OpenType, inofensivos
    # Header PFF2: "FILE" len "PFF2" "NAME" len <nombre\0>. El tema referencia ese nombre.
    raw = dst.read_bytes()
    i = raw.index(b"NAME") + 4
    n = int.from_bytes(raw[i:i + 4], "big")
    return raw[i + 4:i + 4 + n].rstrip(b"\0").decode()


def main():
    data = json.loads(THEMES_JSON.read_text())
    name = sys.argv[1] if len(sys.argv) > 1 else data["active"]
    t = data["themes"][name]

    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)
    f = {k: pf2(k) for k in FONTS}

    box("menu", t["surface"], t["border"], SHADOW)
    box("term", t["surface"], t["border"])
    for part, w in [("w", PAD), ("c", 1), ("e", PAD)]:  # w/e: aire entre texto y borde del resaltado
        png(OUT / f"select_{part}.png", w, 1, t["accent"])
    png(OUT / "stripe.png", 1, 1, t["accent2"])

    (OUT / "theme.txt").write_text(f"""\
# Generado por ~/.config/hypr/scripts/grub-theme.py — tema "{name}". No editar a mano.
title-text: ""
desktop-color: "{t['bg']}"
terminal-font: "{f['small']}"
terminal-box: "term_*.png"

+ boot_menu {{
    left = 50%-{W // 2}  top = 50%-{H // 2 - 60}  width = {W}  height = {H}
    item_font = "{f['item']}"
    selected_item_font = "{f['item']}"
    item_color = "{t['text']}"
    selected_item_color = "{t['surface']}"
    item_height = 92
    item_padding = 0
    item_spacing = 10
    icon_width = 0
    icon_height = 0
    item_icon_space = 0
    menu_pixmap_style = "menu_*.png"
    selected_item_pixmap_style = "select_*.png"
    scrollbar = false
}}

+ image {{ left = 50%-{W // 2}  top = 50%-{H // 2 + 200}  width = 26  height = 160  file = "stripe.png" }}
+ label {{ left = 50%-{W // 2 - 58}  top = 50%-{H // 2 + 215}  width = {W + SHADOW}  height = 190
          text = "{TITLE}" font = "{f['title']}" color = "{t['text']}" }}

+ label {{ id = "__timeout__" left = 50%-{W // 2}  top = 50%+{H // 2 + 60 + SHADOW + 36}  width = {W // 3}  height = 50
          text = "ARRANCA EN %d S" font = "{f['small']}" color = "{t['accent2']}" }}
+ label {{ left = 50%-{W // 2 - W // 3}  top = 50%+{H // 2 + 60 + SHADOW + 36}  width = {W - W // 3 + SHADOW}  height = 50  align = "right"
          text = "ENTER ARRANCAR  /  E EDITAR  /  C CONSOLA"
          font = "{f['small']}" color = "{t['text_muted']}" }}
""")
    print(f"tema '{name}' escrito en {OUT}")


if __name__ == "__main__":
    main()
