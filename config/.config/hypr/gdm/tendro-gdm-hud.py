#!/usr/bin/env python3
# Capa HUD del greeter de GDM: la usa tendro-gdm-theme (como root) cuando la forma del
# escritorio es "hud" (~/.config/hypr/settings/shell.json). Calcula la paleta igual que
# Quickshell (Tokens.qml) y rinde hud/hud.css.in + hud/hud-frame.svg.in.
#
# Uso: tendro-gdm-hud.py <home_usuario> <dir_plantillas> <salida_css> <salida_svg>
#   · forma != hud  -> borra las salidas y sale 0 (el greeter queda sólo con el tema)
#   · forma == hud  -> escribe las salidas; imprime la firma de la paleta
#
# Corre como root leyendo archivos del usuario: de ellos sólo se extraen colores que
# pasan ^#[0-9a-f]{6}$ y la palabra de la forma; nada más llega al CSS. Un symlink
# malicioso a otro archivo no filtra nada: no matchea y se usan los valores de respaldo.
import hashlib, json, os, re, sys

HEX = re.compile(r"^#[0-9a-fA-F]{6}$")
FIXED = {"bg": "#EEF1F5", "surface": "#FFFFFF", "text": "#0F172A", "text_muted": "#475569",
         "accent": "#D97706", "accent2": "#0284C7"}

def load_json(path):
    try:
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}

def theme_css(path):
    out = {}
    try:
        with open(path, encoding="utf-8") as f:
            for m in re.finditer(r"@define-color\s+(\w+)\s+(#[0-9a-fA-F]{6})\s*;", f.read()):
                out[m.group(1)] = m.group(2)
    except OSError:
        pass
    return out

def rgb(h): return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
def hexc(c): return "#" + "".join(f"{round(max(0, min(1, v)) * 255):02x}" for v in c)
def mix(a, b, t): return hexc(tuple(x + (y - x) * t for x, y in zip(rgb(a), rgb(b))))
def lum(h): r, g, b = rgb(h); return 0.2126 * r + 0.7152 * g + 0.0722 * b
def rgba(h, a): r, g, b = (round(v * 255) for v in rgb(h)); return f"rgba({r}, {g}, {b}, {a})"

def main():
    home, tpl_dir, out_css, out_svg = sys.argv[1:5]
    cfg = os.path.join(home, ".config/hypr/settings")
    shell = load_json(os.path.join(cfg, "shell.json"))
    if shell.get("shape") != "hud":
        for p in (out_css, out_svg):
            if os.path.exists(p):
                os.remove(p)
        return 0

    hp = load_json(os.path.join(cfg, "hud_palette.json"))
    source = hp.get("source", "theme")
    pal = dict(FIXED)
    if source == "fixed":
        pal.update({k: v for k, v in hp.items() if k in FIXED and isinstance(v, str) and HEX.match(v)})
    else:
        pal.update({k: v for k, v in theme_css(os.path.join(cfg, "theme.css")).items() if k in FIXED})
        if source == "dynamic":
            dyn = load_json(os.path.join(cfg, "dynamic.json"))
            pal.update({k: v for k, v in dyn.items() if k in FIXED and isinstance(v, str) and HEX.match(v)})
    for k, v in list(pal.items()):
        if not HEX.match(v):
            pal[k] = FIXED[k]

    light = lum(pal["surface"]) > 0.5
    pal.update({
        "panel":  mix(pal["surface"], pal["bg"], 0.55),
        "track":  mix(pal["surface"], pal["text"], 0.10),
        "border": mix(pal["surface"], pal["text"], 0.20),
        "hover":  mix(pal["surface"], pal["text"], 0.06),
        "accent_dark": mix(pal["accent"], "#000000", 0.28),
        "on_accent": "#111111" if lum(pal["accent"]) > 0.45 else "#ffffff",
        "shadow": rgba(pal["text"], 0.14) if light else rgba("#000000", 0.45),
        "focus_glow": rgba(pal["accent2"], 0.35),
    })
    if source == "fixed":
        for k in ("panel", "track", "border"):
            v = hp.get(k)
            if isinstance(v, str) and HEX.match(v):
                pal[k] = v

    with open(os.path.join(tpl_dir, "hud.css.in"), encoding="utf-8") as f:
        css = f.read()
    with open(os.path.join(tpl_dir, "hud-frame.svg.in"), encoding="utf-8") as f:
        svg = f.read()
    sig = hashlib.sha1((json.dumps(pal, sort_keys=True) + css + svg).encode()).hexdigest()[:10]
    pal["sig"] = sig
    for k, v in pal.items():
        css = css.replace("@" + k + "@", v)
        svg = svg.replace("@" + k + "@", v)
    left = re.findall(r"@[a-z_0-9]+@", css + svg)
    if left:
        print("tendro-gdm-hud: marcadores sin valor: " + ", ".join(sorted(set(left))), file=sys.stderr)
        return 1
    for path, text in ((out_css, css), (out_svg, svg)):
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(path, 0o644)
    print(sig)
    return 0

if __name__ == "__main__":
    sys.exit(main())
