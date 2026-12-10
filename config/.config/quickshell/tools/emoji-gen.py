# Genera emoji.json desde emoji-test.txt (Unicode) y las anotaciones CLDR en
# español. Uso (descarga en un directorio aparte; los datos bajados no son confiables, sólo se parsean):
#   d=$(mktemp -d); cd "$d"
#   curl -fsSLO https://unicode.org/Public/emoji/latest/emoji-test.txt
#   curl -fsSL -o es.json https://raw.githubusercontent.com/unicode-org/cldr-json/main/cldr-json/cldr-annotations-full/annotations/es/annotations.json
#   curl -fsSL -o es-derived.json https://raw.githubusercontent.com/unicode-org/cldr-json/main/cldr-json/cldr-annotations-derived-full/annotationsDerived/es/annotations.json
#   python3 -I ~/.config/quickshell/tools/emoji-gen.py "$d" ~/.config/quickshell/emoji.json
import json, re, sys
from pathlib import Path
src = Path(sys.argv[1]); out = Path(sys.argv[2])
ann = {}
for f in ("es.json", "es-derived.json"):
    d = json.loads((src/f).read_text())
    a = d.get("annotations") or d.get("annotationsDerived")
    a = a.get("annotations") if "annotations" in a else a
    for k, v in a.items():
        if isinstance(v, dict): ann.setdefault(k, v)
GROUPS = {"Smileys & Emotion":"caras","People & Body":"personas","Animals & Nature":"naturaleza","Food & Drink":"comida",
          "Travel & Places":"lugares","Activities":"actividades","Objects":"objetos","Symbols":"símbolos","Flags":"banderas"}
rows, group = [], ""
line_re = re.compile(r"^([0-9A-F ]+?)\s*;\s*fully-qualified\s*#\s*(\S+)\s+E[\d.]+\s+(.+)$")
for line in (src/"emoji-test.txt").read_text(encoding="utf-8").splitlines():
    if line.startswith("# group:"):
        group = GROUPS.get(line.split(":",1)[1].strip(), ""); continue
    m = line_re.match(line)
    if not m or group == "": continue  # Component (tonos sueltos) queda afuera
    emo, en = m.group(2), m.group(3)
    if "skin tone" in en: continue     # variantes de tono: 4× el tamaño, se usa la base
    a = ann.get(emo) or ann.get(emo.replace("️","")) or {}
    es = (a.get("tts") or [en])[0]
    kw = " ".join(k for k in a.get("default", []) if k != es)
    rows.append([emo, es, kw, en, group])
out.write_text(json.dumps(rows, ensure_ascii=False, separators=(",", ":")))
print(len(rows), "emoji,", out.stat().st_size // 1024, "KiB")
