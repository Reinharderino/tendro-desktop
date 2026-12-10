# Valle Nevado — Hyprland rice (hip-hop × snowboard)

Fecha: 2026-07-26
Estado: fases 1 y 2 implementadas y verificadas. Fase 3 (wallpaper, hyprtrails,
hyprwinwrap) pendiente. Sin commitear.

## Objetivo

Segundo tema del escritorio Hyprland, con dirección de arte hip-hop × snowboard
(Tech N9ne / ThirtyTwo / Bataleon), que **convive** con el actual Freeride Bold en vez de
reemplazarlo. Aprovecha plugins de Hyprland que hoy están compilados y sin usar, o sin
instalar.

Origen: handoff de Claude Design `design_handoff_valle_nevado_rice` (alta fidelidad,
tokens finales), reinterpretado contra la config real de la máquina — el handoff asumía
`hyprland.conf`, `rofi` y `kitty`, y acá corre `hyprland.lua`, `wofi` y `alacritty`.

## Decisiones y quién las tomó

| Decisión | Valor | Quién |
|---|---|---|
| Alcance | Tema nuevo, conviven | usuario |
| Plugins | borders-plus-plus, hyprbars 24px, hyprtrails, hyprwinwrap | usuario |
| Mecanismo | Un `style.css` por tema + switch por symlink (sin refactor del CSS) | usuario |
| Wordmark | "KEEP TRYING" en vez de "VALLE NEVADO" | usuario |
| Curva tonal del wallpaper | Clipear las dos puntas (gráfico, poster) | usuario |
| `accent2` | `#ff5a1f` | Claude, no objetado |
| Blur | Apagado en Valle Nevado | Claude, no objetado |
| hyprglass | Fuera de este tema | Claude, no objetado |
| Scrim del wallpaper | Añadido para proteger legibilidad de la barra | Claude |
| Peso y color de la barra | `font-weight: 700` y texto en `@text`, no `@text_muted` | usuario |
| Alcance del tema | Además de waybar/wofi/hypr: alacritty, swaync, hyprlock y konsole | usuario |

El pedido del peso vino de que el gris cálido `#8a8378` del handoff se mezclaba con el
colorscheme "Blasphemous" de la terminal (navy `#080d18` + arena `#d4c89a`), que no tenía
nada que ver con el tema nuevo. Se resolvió por los dos lados: la barra subió a `700` y a
`@text`, y la terminal pasó a tener paleta por tema.

## Tokens de color

Los 7 tokens semánticos que consume `ajustes/core/themes.py` (`TOKENS`):

| Token | Valor | Origen en el handoff |
|---|---|---|
| `bg` | `#0a0908` | bg-base |
| `surface` | `#161311` | bg-titlebar |
| `text` | `#eae6df` | text-primary |
| `text_muted` | `#8a8378` | text-muted |
| `accent` | `#ee1e1e` | accent rojo |
| `accent2` | `#ff5a1f` | naranja de la paleta alternativa del propio handoff |
| `border` | `#221f1b` | border |

`accent2` alimenta el gradiente de 45° del borde activo en `resolve_appearance`. El handoff
no define un segundo rojo; usar su naranja alternativo da un degradado rojo→naranja que lee
como calor, no como rojo plano.

Tokens del handoff que **no** entran en los 7 y se usan sueltos en el CSS del tema:
`#3fae5a` (success), `#3b7bd1` (info), `#2a2621` (borde alterno), `#5c574c` (text-faint).

## Geometría

`resolve_appearance` preserva a propósito gaps, blur y rounding, así que la forma no viaja
en el tema y va en el archivo Lua por tema.

| | Freeride Bold | Valle Nevado |
|---|---|---|
| `rounding` | 4 | 0 |
| `border_size` | 3 | 2 |
| `gaps_in` / `gaps_out` | 6 / 10 | 6 / 10 |
| `blur_enabled` | true | false |

Blur apagado porque las superficies del handoff van a `rgba(9,8,7,0.92)`: detrás de algo 92%
opaco el blur no se percibe y sólo cuesta GPU.

## Mecanismo del switch

Ocho symlinks, uno por superficie. Cada uno apunta a `themes/<tema>/...`:

| Enlace | Destino |
|---|---|
| `~/.config/hypr/theme-active.lua` | `themes/%T.lua` — forma + plugins |
| `~/.config/hypr/hyprlock.conf` | `themes/hyprlock/%T.conf` |
| `~/.config/waybar/style.css` | `themes/%T/style.css` |
| `~/.config/waybar/theme-active.jsonc` | `themes/%T/bar.jsonc` — alto vía `include` |
| `~/.config/wofi/style.css` | `themes/%T/style.css` |
| `~/.config/swaync/style.css` | `themes/%T/style.css` |
| `~/.config/alacritty/theme-active.toml` | `themes/%T.toml` — vía `general.import` |
| `~/.local/share/konsole/TendroActive.colorscheme` | `themes/%T.colorscheme` |

Konsole no soporta import, así que el perfil `Garuda.profile` apunta a un nombre fijo
(`ColorScheme=TendroActive`) y el symlink es el que cambia.

**La FUENTE del terminal no va en el archivo del tema.** Vive en `alacritty.toml` y en el
perfil de konsole, y `theme.sh` la muta (`BlexMono` en Freeride, `JetBrainsMono` en Valle
Nevado). Motivo: **fastfetch parsea `alacritty.toml` y no sigue el `import`**, así que con el
bloque `[font]` dentro del tema reportaba `monospace (11.25pt, Regular)` — un default
inventado, ni la fuente ni el tamaño reales. Verificado lanzando fastfetch dentro de un
alacritty de verdad, porque desde otro proceso padre reporta `Terminal → claude` y no
detecta nada.

### Mover un symlink no dispara el live reload

Alacritty vigila por inotify la ruta **resuelta** del import. Al apuntar el symlink a otro
archivo, el watcher sigue en el anterior y la ventana abierta no cambia nunca. `theme.sh`
hace `touch` de `alacritty.toml`, que sí está vigilado, y eso fuerza el reload y la
re-resolución del import.

Konsole cachea el esquema en el proceso: una ventana nueva desde un konsole ya abierto sigue
con el viejo. Hay que cerrar **todas** las ventanas. `theme.sh` lo avisa si detecta konsole
corriendo.

Recarga en caliente: waybar por `SIGUSR2`, swaync por `swaync-client --reload-css`,
alacritty solo (`live_config_reload`). **Konsole y hyprlock toman el tema al abrir una
ventana nueva** — no hay forma de recargarlos en vivo.

Los colores siguen yendo por `themes.json` + TendroSettings, que ya resuelve bordes de
Hyprland y GTK/Qt. El symlink cubre lo que el tema no transporta: forma, tipografía y
plugins.

Entrada nueva en `~/.config/hypr/settings/themes.json` con los 7 tokens; `load_registry`
la fusiona sobre los built-ins (`gotico`, `freeride`).

### Script

`~/.config/hypr/scripts/theme.sh <freeride|valle-nevado>`, ~15 líneas:

1. Mueve los tres symlinks.
2. Marca `active` en `themes.json` y corre el apply de TendroSettings (regenera `theme.css`,
   `appearance.json`, colores GTK/Qt).
3. `hyprctl reload` + reinicio de waybar.

Validar el argumento contra la lista de temas existentes antes de tocar nada: un nombre
inválido no debe dejar symlinks a medio mover.

### Cambio en `hyprland.lua`

Dos cosas:

1. Después de `require("settings").appearance(hl)` (línea 499), un `dofile` de
   `theme-active.lua` para que su forma y sus plugins ganen sobre los defaults.
2. El bloque `hl.config{ plugin = {...} }` de la línea 420 se muda a los dos archivos de
   tema. Deja de estar hardcodeado y pasa a ser propiedad del tema — eso es lo que hace que
   "conviven" sea real: con Freeride Bold activo, hyprtrails y hyprwinwrap no se configuran.

Nota del propio `themes.py`: falta un loader `settings.hyprbars` para que hyprbars siga al
tema por color. Con el `dofile` por tema queda cubierto sin escribir ese loader.

## Waybar

Estructura de módulos **sin cambios**. Sólo piel.

- Alto 42px → **34px**. Pills sin radio.
- Franja de acento `#ee1e1e` de 2px en el borde inferior de la barra.
- Fuente: `JetBrainsMono Nerd Font`.
- Workspace activo: relleno `#ee1e1e`, texto `#0a0908`. Inactivos: transparente, `#8a8378`.

### El dock es intocable en estructura

`group/dock` en `modules-center` se conserva tal cual: los 9 `custom/pin-*` (alacritty,
code, dolphin, chrome, vesktop, whatsapp, telegram, thunderbird, steam), sus menús de botón
derecho vía `dock_menu.xml` / `dock_menu_chrome.xml`, `dock-close.sh`, el separador y
`wlr/taskbar` al final.

Sólo cambia el skin: cuadrados de 24×24 sin redondeo, fondo `#161311`.

### Disciplina de elipsis

El handoff la subraya dos veces porque la sufrió en el mockup. En el título de ventana y en
las etiquetas del taskbar, obligatorio:

```css
white-space: nowrap;
overflow: hidden;
text-overflow: ellipsis;
max-width: <valor fijo>;
```

Sin `max-width` explícito un título largo empuja el dock fuera del centro.

## Plugins

| Plugin | Estado | En Valle Nevado |
|---|---|---|
| `hyprbars` | cargado | 24px, `JetBrainsMono Nerd Font`, `bar_color #161311`, texto `#eae6df`, botones a la derecha |
| `hyprexpo` | cargado | `bg_col` → `#0a0908` |
| `hyprfocus` | cargado | claves planas (ver hallazgos) |
| `hyprwinwrap` | cargado | `class = "hyprwinwrap-bg"`. Sin efecto hasta que exista el video: ninguna ventana matchea. |
| `borders-plus-plus` | **desactivado** | Imposible de configurar bajo config Lua (ver hallazgos). Se dio de baja en vez de dejar `configerrors` sucio. |
| `hyprtrails` | **no existe** | Eliminado del repo oficial, sin repo standalone (ver abajo). |
| `hyprglass` | **desactivado** | Vidrio líquido redondeado contra estética dura sin redondeo. Queda compilado si se lo quiere en Freeride Bold. |

### hyprtrails ya no existe

De los cuatro plugins elegidos, este no se pudo cumplir y no por decisión propia. Estuvo en
`hyprwm/hyprland-plugins` — 10 commits lo mencionan, el último *"hyprtrails: move to gles3"* —
pero **fue eliminado del repo**. `hyprwm/hyprtrails` y `vaxerski/hyprtrails` dan 404. La única
cosa que queda en GitHub es `hyprtrails-wallbash`, un fork de 0 estrellas sin `hyprpm.toml`
(no es instalable por hyprpm) y sin commits desde febrero de 2026.

Un plugin de compositor sin mantenimiento ni manifest, contra un Hyprland cinco versiones más
nuevo, es un crash de sesión esperando. No se instaló.

### hyprwinwrap: de gen3vra, no del oficial

El oficial tampoco lo trae más. Se usó `gen3vra/hyprwinwrap` (19 estrellas, pusheado el mismo
día), que tiene manifest con pin explícito para v0.56.0 → commit
`a72d3eeecfb0eaab64092c23410662ec907ca671`, y el build salió exactamente en ese commit.

Claves confirmadas con `strings`: `class`, `title`, `pos_x`, `pos_y`, `size_x`, `size_y`.
Todas planas, así que el bridge Lua las registra bien y `configerrors` queda en 0 — a
diferencia de las numeradas de borders-plus-plus. Default de `class`: `kitty-bg`.

Queda cargado y configurado en `hyprwinwrap-bg`, sin efecto porque ninguna ventana usa esa
clase. Cuando exista el video:

```
mpv --loop --no-audio --x11-name=hyprwinwrap-bg <video>
```

### Costo de instalar los dos nuevos

`hyprtrails` y `hyprwinwrap` necesitan `hyprpm add`, que en esta máquina choca con el bug
EXDEV (build en `/run/user/1000` tmpfs → store en `/var/cache` btrfs; `rename` no cruza
filesystems). hyprpm reporta el fallo con tres mensajes engañosos distintos según el paso:
`failed to create cache dir`, `failed to install so file`, `Failed to write plugin state`.

Workaround ya probado con hyprglass, por plugin:

1. `mkdir` del directorio del repo en el store antes de correr `hyprpm add`.
2. Copiar el `.so` a mano desde `/run/user/1000/hyprpm/tendro/` al store.
3. Escribir el `state.toml` del repo replicando el formato de los que ya funcionan
   (`[<plugin>] enabled/failed/filename` + `[repository] author/hash/name/rev/url`).

## Wallpaper

Fuente: `~/Documentos/fondo valle.JPEG`, 1600×737, 182 KB. Rider real en Valle Nevado con
los Andes detrás.

### Limitación de resolución

1600px de ancho contra un DP-1 de 3440×1440 son 2.15× de escalado sobre una JPEG ya
comprimida. Va a salir blanda. El tratamiento gráfico (clip de puntas + grano) perdona mucho
porque el grano tapa la interpolación, pero un original de cámara mejoraría el resultado.
**Abierto**: pedir el original al usuario.

### Pipeline (ImageMagick, dos PNG estáticos)

1. **Blanco y negro** (`-colorspace Gray`). Mata el choque del cielo azul con el acento rojo.
2. **Clip de las dos puntas**: niveles agresivos tipo `-level 25%,75%`. Nieve a blanco puro,
   sombras a negro puro, medios estirados a los extremos. La montaña queda como recorte y el
   rider como silueta dura.
3. **Reencuadre a la derecha.** Escalar a altura 1440 (→ 3126×1440), desplazar el plato ~638px
   a la derecha sobre lienzo de 3440, recortar el sobrante derecho y rellenar los 638px de la
   izquierda con `#0a0908` degradado hacia la foto. Efectos:
   - El rider pasa de 0.456 a ~0.66 del ancho — visible con ventanas abiertas.
   - Se recorta la multitud del borde derecho, que era ruido.
   - Los 638px oscuros de la izquierda son justo donde caen las terminales, así que el vacío
     sintético lee como intencional.
4. **Scrim**: banda de `#0a0908` → transparente en los primeros ~120px de alto, y otra suave
   abajo a la izquierda. Necesario porque con los blancos clipeados a `#fff` la nieve
   competiría con la barra.
5. **Grano** (`-attenuate 0.3 +noise Gaussian`) y **viñeta**. El grano cubre el upscale; la
   viñeta separa los bordes de las ventanas del fondo.
6. **Franja diagonal** `#ee1e1e` arriba a la derecha.
7. **Wordmark** "KEEP **TRYING**" en Anton 64px, `KEEP` en `#eae6df` y `TRYING` en `#ee1e1e`,
   abajo a la derecha, opacidad ≤0.5 donde pueda solaparse con un panel.

Salidas: un PNG 3440×1440 para DP-1 y un recorte propio 1920×1080 para DP-2. Los sirve
hyprpaper, como ya se hace.

### hyprwinwrap

Sigue esperando **video**, no foto. Queda configurado y apagado; se enciende con una línea
(mpv en loop) cuando aparezca el asset.

## Fuentes a instalar

| Fuente | Origen | Por qué |
|---|---|---|
| Barlow Condensed | `jpt/barlow`, 18 OTF a `~/.local/share/fonts/barlow/` (2.6 MB) | Chrome de UI: waybar, swaync, wofi, hyprlock |
| JetBrains Mono Nerd | `extra/ttf-jetbrains-mono-nerd` 3.4.0-2 | Terminal (alacritty, konsole) y hyprbars |
| Anton | TTF de Google Fonts a `~/.local/share/fonts` | Sólo el wordmark del wallpaper |

**Crítico**: la de terminal tiene que ser la variante Nerd, no `ttf-jetbrains-mono` pelado.
El dock usa glyphs de Nerd Font (`󰆍 󰨞 󰉋 󰊯 󰙯 󰓓 󰀻`) y sin ellos se rompen todos los iconos.
Barlow tampoco los trae, así que el chrome lleva `Symbols Nerd Font` como fallback.

Anton no existe en los repos (no hay `ttf-anton`); es un archivo OFL suelto, sin AUR.

### Desvío del handoff: Barlow Condensed en el chrome

El handoff pedía monoespaciada en **todo** el chrome. Se cambió a Barlow Condensed en
waybar, swaync, wofi y hyprlock; JetBrains Mono queda sólo en la terminal.

Motivo: Barlow es la condensada del design system Freeride desde el principio — el CSS de
waybar decía literalmente que IBM Plex Sans Condensed *"sustituye a Barlow Condensed del
DS"*, porque Barlow no estaba instalada. Ahora está, con **18 pesos reales**, así que el
`font-weight: 700` que se pidió sale de un archivo Bold de verdad y no sintetizado. El
cambio cierra ese TODO en los dos temas a la vez.

**Barlow Mono se descartó**, aunque se probó (`tetraoxygen/barlow-mono`). Es un solo
archivo, `BarlowMono-Medium.otf`: un único peso y 391 codepoints. Medido, le faltan
box-drawing, bloques, powerline, glyphs Nerd y flechas, y no se declara monoespaciada
(`spacing` vacío en fontconfig). En la terminal eso rompe los separadores de starship, las
cajas de btop y los bloques de fastfetch. El upstream `jpt/barlow` no tiene variante Mono
en absoluto: el mono es trabajo en curso sólo del fork.

## Riesgos

- **hyprtrails / hyprwinwrap son plugins de compositor**: si crashean, se cae la sesión con
  las ventanas abiertas. Probar uno por vez, no los dos juntos. Salida de emergencia: TTY +
  `hyprpm disable <plugin>`.
- **El CSS por tema divergirá.** Es la consecuencia aceptada de la opción elegida: cada
  ajuste futuro de waybar hay que hacerlo dos veces o se desincronizan los temas.
- **`hyprland.lua` es source of truth único** y se le saca el bloque de plugins. Un error de
  sintaxis ahí deja la sesión sin config. Probar con `hyprctl reload` antes de dar por bueno.

## Abierto

- Original en resolución completa de `fondo valle.JPEG` (la copia es 1600×737, 182 KB).
- Asset de video para hyprwinwrap.
- Si hyprglass se activa en Freeride Bold (fuera del alcance de este spec).
- `borders-plus-plus`: recuperarlo si el bridge Lua registra claves de plugin.
- **El wallpaper no está en `theme.sh`.** `wallpaper.json` es global, así que volver a
  Freeride Bold deja el fondo de Valle Nevado puesto. Decidir si el wallpaper entra al
  switch (habría que guardar el de cada tema) o si queda como ajuste aparte.
- `hyprtrails` y `hyprwinwrap` siguen sin instalar.
- El rider no tiene el *lift* local que pedía el diseño: sobre la montaña oscura se
  pierde un poco. Requiere máscara, no un ajuste global.
- El fix de `theming_bridge.py` está sin commitear en el repo de TendroSettings, igual que
  `themes.py` y `tests/test_themes.py`, que nunca se habían commiteado.
- Dos daemons de wallpaper corriendo a la vez: `hyprpaper` y `awww-daemon`, ambos con capa
  a pantalla completa en DP-1. Sobra uno; decidir cuál antes de generar el wallpaper.

## Apps de terminal

No llevan archivo de tema propio. Las que pueden, usan los **16 colores ANSI del
emulador**, que ya cambian con el tema en alacritty y konsole. Una sola fuente de verdad en
vez de seis archivos que se desincronizan.

| App | Cómo sigue al tema |
|---|---|
| `bat` | `BAT_THEME="ansi"` en `.bashrc` |
| `fzf` | `FZF_DEFAULT_OPTS="--color=16 …"` en `.bashrc` |
| `btop` | `color_theme = "Default"` (built-in, usa el terminal) + `theme_background = false` |
| `micro` | `colorscheme: "simple"`, que usa los 16 del terminal en vez de paleta propia |
| `fastfetch` | colores por **nombre ANSI** (`"keys": "red"`), no hex |
| `starship` | El único con hex: paleta propia (ver abajo) |

Ojo con `.bashrc`: tiene `[[ $- != *i* ]] && return` arriba, así que las variables sólo
existen en shells interactivas. Verificar con `bash -ic`, no con `bash -lc`.

`bat` con tema `ansi` pierde matices de sintaxis respecto a un `.tmTheme` (16 colores contra
256), pero queda coherente con el tema, que es lo que se pidió.

### starship

Es el único que no puede seguir ANSI porque su config es hex. Pero todo el formato
referencia nombres semánticos (`color_orange`, `color_aqua`…), así que en vez de duplicar las
180 líneas del archivo se define una **segunda paleta** y `theme.sh` muta la única línea que
cambia:

```
palette = 'valle_nevado'   # o 'gruvbox_dark' para Freeride
```

El primer segmento del prompt (os/username) usa `color_orange`, así que ahí va el acento
rojo; después gold, teal y azul dan el degradado del resto.

## Wallpaper: lo que se construyó

`~/.config/hypr/scripts/wallpaper-valle-nevado.sh [foto]`, re-ejecutable. Genera
3440×1440 para DP-1 y 1920×1080 para DP-2 en `~/Imágenes/valle-nevado/`.

Se aplica por el use-case `ApplyWallpaper` de TendroSettings, **no** editando
`hyprpaper.conf`, que se autogenera y advierte "NO editar a mano".

### Desvío del diseño: techo de luminancia

El diseño pedía clip de las dos puntas con nieve a **blanco puro**. Se implementó así y el
resultado era inusable: el 40% inferior de la pantalla quedaba `#fff` y peleaba con cada
ventana. El scrim superior no alcanzaba porque el problema estaba abajo.

Se agregó `+level 3%,50%` **después** del clip: conserva la estructura de alto contraste y
las formas duras del look poster, pero baja el blanco a gris medio. El look gráfico se
mantiene; la usabilidad como fondo aparece.

### El gotcha de `+append` y `+repage`

Dos intentos con un solo `magick` encadenado dieron resultados imposibles de depurar: el
wordmark salía partido, "KEEP" abajo a la izquierda y "TRYING" al centro. Dos causas:

1. `+append` deja la página en `302x228` con la imagen en `683x228`. El `-composite`
   posiciona contra la **página**, no contra la imagen. Se arregla con `+repage`.
2. `-gravity` es un ajuste que **persiste** entre composites y se filtraba al `+append`.

El pipeline quedó partido en pasos con archivos intermedios en un `mktemp -d`. Más largo,
pero cada paso se puede mirar por separado — que es exactamente lo que hizo falta.

Además: ImageMagick no resuelve la fuente por familia (`-font Anton` da
`unable to read font`). Va la ruta al TTF.

## Hallazgos de la implementación

Cosas que sólo aparecieron al construirlo. Todas ya están aplicadas en el código.

### GTK CSS no soporta `max-width`

El handoff insiste en truncar el título con elipsis. En GTK eso **no** se hace por CSS:
waybar muere al arrancar con `'max-width' is not a valid property name` y te deja sin barra.
El truncado va como `"max-length": 48` (en caracteres) en el JSON del tema.

### waybar no expande `$HOME` en `include`

Con `"include": ["$HOME/..."]` el archivo se ignora **en silencio**; con ruta absoluta
funciona. Los `menu-file` y `exec` del mismo `config.jsonc` sí expanden `$HOME`, así que es
una inconsistencia de waybar. El `include` usa ruta absoluta a propósito.

### El alto de la barra no es el que se configura

`"height": 42` produce una capa de **46px**: el contenido fuerza +4px. No es un bug nuevo,
era así antes del tema. El alto vive en `themes/<t>/bar.jsonc` vía `include`, para que siga
al tema sin duplicar `config.jsonc` (que define el dock).

### El built-in `freeride` es una paleta CLARA

`BUILTIN_THEMES["freeride"]` tiene `bg #f2f4f5` / `text #111111`: es la paleta de la web
Nieve Chile, no la del escritorio. Aplicarlo pondría las apps GTK/Qt en claro — por eso
`active` seguía en `gotico` y nadie lo había cambiado nunca. `theme.sh` mapea el tema del
escritorio al del design system: `freeride → gotico`, `valle-nevado → valle-nevado`.

### `borders-plus-plus` es inconfigurable bajo config Lua

El bridge Lua no registra sus claves. `add_borders`, `border_size_1`, `col.border_1` y
`natural_rounding` dan todas `unknown config key`, por config y por `hyprctl eval` igual;
`hyprctl keyword` está bloqueado de entrada (`keyword can't work with non-legacy parsers`).

Lo insidioso: el valor **queda pegado** en el estado del plugin. Se sacó la clave del
archivo, se recargó, y `add_borders` seguía en `1`. O sea que parece funcionar hasta el
próximo arranque de Hyprland, donde el parse corre antes de que el `.so` cargue y vuelve al
default. Un plugin que funciona hasta reiniciar es peor que no tenerlo, así que se desactivó.
Misma clase de incompatibilidad que hyprswitch. Re-evaluar si el bridge arregla las claves
de plugin.

### `hyprfocus` usa claves planas

`strings hyprfocus.so` da `enable`, `shrink_percentage`, `fade_opacity`, `animate_floating`,
`only_on_monitor_change`, `slide_height`, `keyboard_focus_animation`, `mouse_focus_animation`.
No existen las sub-tablas `shrink.*` / `flash.*` contra las que estaba escrito el bloque
`if hyprfocus then` de `hyprland.lua` — que además era código muerto, porque el global
`hyprfocus` es `nil`. Se eliminó y `shrink_percentage` pasó a la tabla de config, plano.

También `bar_text_weight` de hyprbars devuelve `invalid type (internal error)`: se quitó.

### TendroSettings abortaba el apply sin Plasma

`theming_bridge.py` llamaba a `plasma-apply-colorscheme` y lanzaba `ThemingError` si no
existía. Tras eliminar KDE en julio ese binario no está, así que el apply moría **después**
de escribir `appearance.json` y `app_colors.json` pero **antes** de `theme.css` y de guardar
el tema activo, dejando el escritorio a medio pintar.

Arreglado en el repo de TendroSettings: `_exec` acepta `optional=True` y `apply_kde_scheme`
lo usa. La ausencia de Plasma ya no aborta el resto (GTK, theme.css); un binario presente que
falla sigue lanzando. kdeglobals lo escribe el use-case, no esa llamada, así que Dolphin y
Okular siguen recibiendo el color — lo toman al reabrirse en vez de en vivo.

Cambió el contrato, así que cambió el test: `test_apply_kde_scheme_binario_ausente_lanza` →
`test_apply_kde_scheme_binario_ausente_no_lanza`, más uno nuevo que fija que `gsettings`
ausente **sí** sigue siendo error. Suite completa: 342 passed.

## Verificación

Resultados de la corrida del 2026-07-26:

| Criterio | Resultado |
|---|---|
| `configerrors` vacío en ambos temas | ✅ 0 líneas |
| Ida y vuelta entre temas ×2 sin residuos | ✅ los 5 valores dan la vuelta en ambos sentidos |
| `rounding` 0 en Valle / 4 en Freeride | ✅ |
| `border_size` 2 / 3 | ✅ |
| `blur` false / true | ✅ |
| `hyprbars` 24px JetBrainsMono / 20px Fira | ✅ |
| Barra a 34px, `y=0`, en ambos monitores | ✅ `xywh: 0 0 3440 34` y `3440 0 1920 34` |
| `reserved` = alto de la barra | ✅ `0 34 0 0` en ambos |
| waybar sobrevive los switches | ✅ |
| `theme.sh` nombre inválido → exit 1, sin mover symlinks | ✅ |
| `theme.sh` archivo faltante → exit 1, sin mover symlinks | ✅ |
| Suite de TendroSettings | ✅ 342 passed |

Sin verificar todavía, requiere ojo humano:

- Los 9 pins del dock siguen lanzando y sus menús de botón derecho siguen abriendo.
- Un título de ventana largo no descentra el dock (el `max-length: 48` es una apuesta;
  puede necesitar ajuste según el ancho real del ultrawide).
