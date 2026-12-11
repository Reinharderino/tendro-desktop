-- #######################################################################################
-- HYPRLAND CONFIG (Lua) - macOS Style & UX Friendly
-- SOURCE OF TRUTH: este archivo es la única config de Hyprland (hyprland.conf eliminada
-- el 2026-06-11; el parser hyprlang legacy quedó deprecado en 0.55).
-- #######################################################################################

-- Importar cargador de ajustes dinámicos
local settings = require("settings")

-- Cargar configuración de wallpaper (ejemplo de uso de settings)
local wp_settings = settings.load("wallpaper", {
    monitors = {}
})

------------------
---- MONITORS ----
------------------

-- CAPA PERSONAL (~/.config/hypr/local.lua, opcional): monitores, binds y programas de
-- ESTA máquina. tendro-desktop trae sólo lo genérico; lo propio vive ahí. pcall: un
-- local.lua roto o ausente nunca tumba la config.
local LOCAL = {}
do
    local ok, mod = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/local.lua")
    if ok and type(mod) == "table" then LOCAL = mod end
end
if type(LOCAL.apply) == "function" then pcall(LOCAL.apply, hl) end

-- Catch-all para cualquier otro monitor que se conecte.
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-------------------
---- ENTORNO ----
-------------------

-- Qt/KF6 (Dolphin, etc.) necesitan un platform theme explícito bajo Hyprland
-- (XDG_CURRENT_DESKTOP=Hyprland no autoselecciona ninguno). Usamos qt6ct: sirve
-- estilo Breeze + paleta dark desde ~/.config/qt6ct/qt6ct.conf SIN depender de
-- plasma. Ojo: el theme "kde" (plasma-integration) arrastra xdg-desktop-portal-kde
-- -> plasma-workspace entero, por eso NO se usa. Chrome (Qt5) toma dark de su
-- propio Settings->Appearance->Dark, ya no del shim plasma5-integration.
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
-- Electron/Chromium (Vesktop) miran XDG_SESSION_TYPE para usar el portal de
-- captura; sin ella compartir pantalla da una "Pantalla 1" negra y sin selector.
hl.env("XDG_SESSION_TYPE", "wayland")
-- Editor de terminal por defecto (Yazi, git, etc.): Fresh, estilo VS Code.
hl.env("EDITOR", "fresh")
hl.env("VISUAL", "fresh")

-- GDM arranca la sesión con PATH=/usr/local/bin:/usr/bin, y ~/.local/bin sólo se
-- agrega en el bloque interactivo de ~/.bashrc. Resultado: todo lo lanzado sin shell
-- (wofi, keybinds, exec_cmd) no encontraba claude-voz, lpd8-launch, etc.
-- El guard evita que el prefijo se acumule: `env` hace setenv() en el propio
-- compositor, así que cada `hyprctl reload` volvería a leer el PATH ya modificado.
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
if not path:find("/.local/bin", 1, true) then
    path = os.getenv("HOME") .. "/.local/bin:" .. path
end
hl.env("PATH", path)

-------------------
---- AUTOSTART ----
-------------------

-- Shell de escritorio: "quickshell" (OSD + notificaciones + dashboard propios,
-- ~/.config/quickshell) o "legacy" (swayosd + swaync, lo de antes). Lo escribe
-- scripts/shell-mode.sh, que además hace el cambio en vivo (enmascara swaync,
-- mata/arranca procesos) y `hyprctl reload`. Acá sólo se elige qué arrancar y
-- qué hacen los binds; no editar shell.json a mano sin pasar por el script.
local SHELL_CFG = settings.load("shell", { mode = "quickshell", bar = "waybar" })
local SHELL_MODE = SHELL_CFG.mode
local QS = SHELL_MODE ~= "legacy"
-- La barra tiene switch propio (`shell-mode.sh bar ...`): la de Quickshell se arma
-- por fases y waybar sigue de barra hasta que esté a la par. En legacy, siempre waybar.
local QS_BAR = QS and SHELL_CFG.bar == "quickshell"

hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpm reload -n") -- carga los plugins habilitados; dispara reloadConfig() tras el init de cada plugin
    -- hyprmosaic (plugin propio, no va por hyprpm): se carga desde su carpeta si está
    -- compilado, y un reload aplica su bloque de config (su init no recarga solo).
    hl.exec_cmd([[sh -c 'P="$HOME/.config/hypr/plugins/hyprmosaic/hyprmosaic.so"; [ -f "$P" ] || exit 0; hyprctl plugins list | grep -q hyprmosaic || hyprctl plugin load "$P" && sleep 1 && hyprctl reload']])
    -- Primer arranque tras install.sh: plugins de hyprpm y tema necesitan la sesión,
    -- así que el instalador deja una marca y acá se abre la terminal que lo termina.
    hl.exec_cmd([[sh -c '[ -f "$HOME/.local/state/tendro-desktop/firstrun" ] || exit 0; sleep 4; alacritty --title "Tendro: primer arranque" -e "$HOME/.config/hypr/scripts/tendro-firstrun.sh"']])
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE QT_QPA_PLATFORMTHEME")
    -- xdg-desktop-portal 1.22 exige graphical-session.target activo (Requisite=);
    -- GDM no lo activa para sesiones no-systemd como esta, así que lo hacemos vía
    -- nuestro hyprland-session.target (~/.config/systemd/user/). Sin esto no hay
    -- screen share ni file pickers de portal.
    hl.exec_cmd("systemctl --user start hyprland-session.target")
    -- gnome-keyring: ÚNICA fuente del Secret Service (org.freedesktop.secrets).
    -- Lo usan Chrome (--password-store=gnome-libsecret), Bitwarden y Parabolic.
    -- El puente ksecretd de kwallet quedó neutralizado (overrides DBus de usuario,
    -- 2026-06-14) porque competía por el bus y rompía el descifrado de cookies de
    -- Chrome de forma no determinista. kwallet6 nativo sigue solo para VS Code.
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    -- OSD de volumen/mute según SHELL_MODE. Quickshell lee PipeWire directo (los binds
    -- XF86 sólo ajustan con wpctl); swayosd dibuja cuando lo llama swayosd-client.
    if QS then
        -- Por la unidad (systemd/user/quickshell.service, Restart=on-failure) para que
        -- reviva si se cae. El import va en la MISMA línea: exec_cmd es asíncrono y el
        -- dbus-update-activation-environment de arriba podría no haber corrido aún;
        -- sin HYPRLAND_INSTANCE_SIGNATURE/WAYLAND_DISPLAY qs no encuentra el compositor, y
        -- sin LANG Qt cae a locale "C" (fechas y acentos).
        hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE LANG && systemctl --user start quickshell")
    else
        hl.exec_cmd("swayosd-server")
    end
    hl.exec_cmd("anyrun daemon") -- lanzador (SUPER+SPACE); sin daemon arranca en modo standalone y tarda más
    hl.exec_cmd("wl-paste --type text --watch cliphist store")  -- historial de portapapeles: texto
    hl.exec_cmd("wl-paste --type image --watch cliphist store") -- historial de portapapeles: imágenes
    hl.exec_cmd("hypridle") -- idle: bloquea a 10 min, apaga pantallas a 15 (hypridle.conf)
    -- Filtro de luz azul por horario (hyprsunset.conf). Se lanza acá y no por el
    -- hyprsunset.service que trae el paquete: ese cuelga de graphical-session.target,
    -- que en esta sesión lo levantamos nosotros unas líneas más arriba, así que el
    -- orden quedaría atado a una carrera. Acá es determinista, como el resto.
    hl.exec_cmd("hyprsunset")
    -- Notificaciones. En modo quickshell las sirve el `qs` de arriba y swaync.service
    -- está ENMASCARADO (lo hace shell-mode.sh): su .service de D-Bus reclama
    -- org.freedesktop.Notifications y, si arrancaba primero, le ganaba el nombre a qs.
    -- En legacy: daemon swaync; sin él Chrome renderiza las suyas como ventana tileada.
    -- Por la unidad y no con exec pelado: swaync también es activable por D-Bus
    -- (SystemdService=swaync.service), y si llegaba una notificación antes de este exec
    -- corrían dos arranques; el perdedor dejaba swaync.service en failed
    -- ("already running"). Con los dos caminos pasando por systemd, se deduplica solo.
    if not QS then
        hl.exec_cmd("systemctl --user start swaync")
    end
    if not QS_BAR then hl.exec_cmd("waybar") end -- con QS_BAR la barra es Bar.qml del qs de arriba
    hl.exec_cmd("hyprpaper") -- estáticos; los animados los restaura settings.wallpaper (swww/awww)
    settings.wallpaper(hl) -- wallpapers animados de wallpaper.json (arranca swww/awww si hace falta)
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    if type(LOCAL.autostart) == "function" then pcall(LOCAL.autostart, hl) end -- programas propios (local.lua)
    settings.autostart(hl) -- comandos de usuario de autostart.json (después del bloque crítico)
end)

hl.on("hyprland.shutdown", function()
    -- graphical-session.target tiene StopWhenUnneeded; al parar nuestro target
    -- caen con él los portales y demás servicios ligados a la sesión gráfica.
    hl.exec_cmd("systemctl --user stop hyprland-session.target")
end)

-------------------
---- URGENCIAS ----
-------------------

-- El accent2 del design system es color de BALIZA: se reserva para lo urgente y
-- hasta ahora sólo lo usaba swaync. `window.urgent` lo trae al compositor: cuando
-- una app pide atención estando en otro workspace, el aviso ya no depende de que
-- mires la barra. El color sale del tema ACTIVO (settings/themes.json), así que
-- cambia solo con theme.sh y no hay un hex duplicado acá.
--
-- freeride no está en themes.json (su paleta vive en el .lua), de ahí el fallback.
local ds_themes = settings.load("themes", { active = "", themes = {} })
local ds_active = ds_themes.themes[ds_themes.active] or {}
local URGENT_HEX = (ds_active.accent2 or "#d93c05"):gsub("#", "")
local URGENT_COLOR = "rgb(" .. URGENT_HEX .. ")"

hl.on("window.urgent", function(win)
    -- win es userdata (HL.Window) y puede venir nil si la ventana muere entre el
    -- evento y el callback: pcall en vez de comparar tipos.
    local ok, title = pcall(function() return win.title end)
    if not ok or type(title) ~= "string" or title == "" then
        title = "Una ventana pide atención"
    end
    hl.notification.create({
        text      = "⚠  " .. title,
        timeout   = 4000,
        color     = URGENT_COLOR,
        font_size = 15,
    })
end)

---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "altgr-intl",

        numlock_by_default = true, -- numpad activo al iniciar sesión

        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = true,
        },
    },
})

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 10,
        border_size = 3,

        -- Permite tearing en ventanas con la regla `immediate` (juegos): el frame se
        -- presenta sin esperar al vsync del compositor -> elimina el frame de lag de input.
        allow_tearing = true,

        -- Snap: al soltar una ventana FLOTANTE cerca de un borde (de pantalla o de
        -- otra flotante) queda pegada en vez de a 3px. Sólo aplica a flotantes;
        -- el tiling no lo usa. respect_gaps hace que se pegue al gap del tema,
        -- no al pixel del borde, así los flotantes quedan alineados con los tiles.
        snap = {
            enabled       = true,
            window_gap    = 10,
            monitor_gap   = 10,
            respect_gaps  = true,
            border_overlap = false,
        },

        col = {
            active_border   = "rgba(7a9e4bff)",
            inactive_border = "rgba(595959aa)",
        },

        layout = "dwindle",
    },

    misc = {
        -- VRR (FreeSync/G-Sync). 2 = solo en fullscreen (evita flicker en el escritorio
        -- con NVIDIA). Requiere __GL_GSYNC_ALLOWED=1 / __GL_VRR_ALLOWED=1 en /etc/environment.
        vrr = 2,
    },

    decoration = {
        rounding = 4,

        -- Transparencia LEVE estilo Compiz. La ventana activa casi opaca, la inactiva
        -- un punto más translúcida para dar profundidad. NO lo pisa appearance.json
        -- (que solo gestiona rounding/blur/colores), así que este es su source of truth.
        active_opacity     = 0.96,
        inactive_opacity   = 0.90,
        fullscreen_opacity = 1.0, -- video/juegos a pantalla completa siempre opacos

        -- Atenúa (no transparenta) la inactiva: refuerza el foco sin comerse legibilidad.
        dim_inactive = true,
        dim_strength = 0.08,

        -- Atenúa la ventana padre mientras un modal está abierto (ver regla float-modal-dialogs).
        dim_modal = true,

        blur = {
            enabled = true,
            size    = 3,
            passes  = 1,
        },

        -- Sombra dura estilo Freeride Bold (= box-shadow: 5px 5px 0 #111 del site):
        -- sharp desactiva el blur, offset la proyecta abajo-derecha, color tinta sólido.
        shadow = {
            enabled      = true,
            sharp        = true,
            range        = 5,
            render_power = 2,
            offset       = "5 5",
            color        = "rgba(111111ff)",
        },
    },

    animations = {
        enabled = true,

        -- Del workspace 10 al 1 (y al revés) anima como un paso más, no como un
        -- salto de 9 escritorios hacia atrás. Sólo afecta al slide, no al orden.
        workspace_wraparound = true,
    },

    dwindle = {
        preserve_split = true,
    },

    cursor = {
        -- Esconde el puntero tras 3s quieto. En un 3440x1440 viendo video o
        -- leyendo, el cursor parado en medio de la imagen es ruido puro; vuelve
        -- solo con el primer movimiento.
        inactive_timeout = 3,
    },

    binds = {
        -- Pulsar el workspace en el que YA estás vuelve al anterior. Convierte
        -- SUPER+<n> en un toggle sin gastar un bind nuevo.
        workspace_back_and_forth = true,
    },

    render = {
        -- Pareja de general.allow_tearing: con scanout directo el buffer del juego
        -- va al plano del monitor sin pasar por el compositor -> se ahorra una copia
        -- y un frame de latencia. 2 = sólo cuando la app declara content type "game",
        -- así el escritorio normal sigue componiéndose igual (importa con NVIDIA:
        -- el scanout incondicional le saca flicker al cambiar de ventana).
        direct_scanout = 2,
    },
})

-- Blur real para las pills flotantes de Waybar (frosted glass).
-- ignore_alpha 0.2: los gaps transparentes de la barra NO se desenfocan, solo las
-- pills (alpha 0.55). Sin esto el frosted se ve plano.
hl.layer_rule({ match = { namespace = "waybar" }, blur = true, ignore_alpha = 0.2 })
-- Lo mismo para la barra de Quickshell (Bar.qml): sus islas al 88 % en goretex/parkrat/sub-bass.
hl.layer_rule({ match = { namespace = "qs-bar" }, blur = true, ignore_alpha = 0.2 })
-- Capa "suave" de Quickshell (shell.json shape: soft): notch, dock y ventanas sueltas
-- van al 82 %; el blur es lo que hace que se lea como vidrio y no como lavado.
-- ignore_alpha: la parte totalmente transparente de esas ventanas no se desenfoca.
for _, ns in ipairs({ "qs-notch", "qs-dock", "qs-notifications", "qs-osd", "qs-dashboard", "qs-session", "qs-wallpaper", "qs-capture", "qs-home" }) do
    hl.layer_rule({ match = { namespace = ns }, blur = true, ignore_alpha = 0.2 })
end

-- #######################################################################################
-- ANIMACIONES ESTILO COMPIZ
-- overshot  = rebote elástico (zoom al abrir); genie = frenada con tirón (encoger/minimizar);
-- snappy    = respuesta casi inmediata para mover/redimensionar; linear = loop del borde.
-- Nota: se definen ANTES de settings.animations(), que lee animations.json (hoy vacío),
-- así que estos leaves son el source of truth de las animaciones individuales.
-- #######################################################################################
hl.curve("overshot", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.0 } } })
hl.curve("genie",    { type = "bezier", points = { { 0.36, 0 }, { 0.66, -0.4 } } }) -- undershoot: tirón tipo genie
hl.curve("snappy",   { type = "bezier", points = { { 0.2, 1 }, { 0.2, 1 } } })
hl.curve("linear",   { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })

-- Ventanas: popin corto al abrir y al cerrar. Aplanado a propósito, igual que el
-- shrink de hyprfocus (ver themes/whiteout.lua): el rebote elástico deforma la
-- tarjeta de borde duro y arruina la sombra desplazada.
-- Acá NO va un leaf `windows`: es el PADRE de windowsIn/windowsOut, y los hijos
-- explícitos de abajo lo pisan entero. Definirlo era una línea muerta (decía
-- overshot y nunca corrió). Si alguna vez se quiere el rebote Compiz, se cambia
-- el bezier de estos dos leaves, no se reintroduce el padre.
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 5, bezier = "snappy",   style = "popin 100%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 5, bezier = "snappy",   style = "popin 100%" })
-- Mover/redimensionar tiles: frenada corta -> el resize se siente "líquido".
hl.animation({ leaf = "windowsMove", enabled = true, speed = 5, bezier = "snappy" })

-- Borde: transición suave al cambiar foco. El borde es ahora un color sólido pistacho
-- (Freeride Bold, borde duro), así que se quita el loop de borderangle (ya no gira nada).
hl.animation({ leaf = "border",      enabled = true, speed = 8,   bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = false })

-- Fades: dim del inactivo y capas (menús/launcher) entran suave con leve rebote.
hl.animation({ leaf = "fade",        enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "layers",      enabled = true, speed = 4, bezier = "snappy",   style = "popin 100%" })

-- ¿Está cargado este plugin? Las opciones `plugin:<x>:*` sólo existen con el plugin
-- cargado; sin él Hyprland marca cada clave como "unknown config key" (máquina recién
-- instalada, o hyprpm sin compilar tras actualizar Hyprland). El reload que dispara
-- `hyprpm reload` al cargarlos vuelve a pasar por acá y las aplica.
local function has_plugin(name)
    local want = string.gsub(string.lower(name), "[^%w]", "")
    for _, p in ipairs(hl.get_loaded_plugins()) do
        if string.gsub(string.lower(p.name or ""), "[^%w]", "") == want then return true end
    end
    return false
end

-- Flash de foco (plugin hyprfocus). Sin estos dos leaves corría con los defaults
-- del plugin, más lentos que el resto del escritorio. La salida es más rápida que
-- la entrada: el destello avisa, la vuelta no tiene que contarse.
-- Guardado por get_loaded_plugins: el primer parse corre ANTES de `hyprpm reload -n`,
-- cuando los leaves todavía no existen, y eso tiraba el banner rojo en cada login.
-- El reloadConfig() que dispara el plugin al cargar vuelve a pasar por acá y los define.
for _, p in ipairs(hl.get_loaded_plugins()) do
    if p.name == "hyprfocus" then
        hl.animation({ leaf = "hyprfocusIn",  enabled = true, speed = 9, bezier = "snappy" })
        hl.animation({ leaf = "hyprfocusOut", enabled = true, speed = 7, bezier = "snappy" })
    end
end

-- Escritorios: deslizamiento con desvanecido (desktop slide de Compiz).
hl.animation({ leaf = "workspaces",       enabled = true, speed = 6, bezier = "overshot", style = "slidefade 15%" })
-- Minimizar a "special" (Cmd+M / Cmd+Shift+M): genie vertical hacia el "dock".
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 6, bezier = "genie", style = "slidefadevert 20%" })

-- ── Capa de movimiento "física" (sólo con shell.json shape: soft) ──────────────
-- El aplanado de arriba existe por las tarjetas de borde duro con sombra desplazada;
-- en la capa suave (radios grandes, sombra difusa) el rebote ya no deforma nada, así
-- que acá va el movimiento con resorte. Cada leaf en su pcall: si el fork Lua no
-- conoce un estilo, se queda el de arriba y la config sigue (los binds de abajo
-- NUNCA deben depender de esto). Respaldo: hyprland.lua.bak-claude-anim
if QS and SHELL_CFG.shape == "soft" then pcall(function()   -- nada de acá adentro puede tumbar la config
    local function try(f) pcall(f) end
    try(function() hl.curve("spring",    { type = "bezier", points = { { 0.34, 1.56 }, { 0.64, 1 } } }) end) -- easeOutBack: entra pasándose y vuelve
    try(function() hl.curve("wobble",    { type = "bezier", points = { { 0.30, 1.30 }, { 0.50, 1 } } }) end) -- overshoot leve al soltar una ventana
    try(function() hl.curve("glide",     { type = "bezier", points = { { 0.16, 1 },    { 0.30, 1 } } }) end) -- easeOutExpo: arranca rápido, aterriza lento
    try(function() hl.curve("swoosh",    { type = "bezier", points = { { 0.55, 0 },    { 0.80, 0.30 } } }) end) -- easeIn: se va acelerando
    -- Ventanas: nacen desde 70 % con resorte; se van encogiendo como absorbidas (gnomed).
    try(function() hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4.5, bezier = "spring", style = "popin 70%" }) end)
    try(function() hl.animation({ leaf = "windowsOut",  enabled = true, speed = 3.5, bezier = "swoosh", style = "gnomed" }) end)
    try(function() hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.5, bezier = "wobble" }) end)
    try(function() hl.animation({ leaf = "fadeIn",      enabled = true, speed = 4,   bezier = "glide" }) end)
    try(function() hl.animation({ leaf = "fadeOut",     enabled = true, speed = 3,   bezier = "swoosh" }) end)
    -- Menús, launcher, notch: popin con resorte.
    try(function() hl.animation({ leaf = "layersIn",    enabled = true, speed = 4,   bezier = "spring", style = "popin 85%" }) end)
    try(function() hl.animation({ leaf = "layersOut",   enabled = true, speed = 3,   bezier = "swoosh", style = "popin 90%" }) end)
    -- Escritorios: deslizamiento largo con desvanecido y aterrizaje suave; el OSD
    -- de Quickshell (WorkspaceOsd.qml) dice a cuál llegaste.
    try(function() hl.animation({ leaf = "workspaces",  enabled = true, speed = 5,   bezier = "glide",  style = "slidefade 35%" }) end)
end) end

-- #######################################################################################
-- KEYBINDINGS - macOS Inspired
-- #######################################################################################

local mainMod = "SUPER"

-- Application Launchers
-- El 3er arg { description = ... } lo reporta `hyprctl binds` y lo muestra
-- TendroSettings > Keybindings > Del sistema. Mantener la descripción en sync
-- con lo que hace el bind: es la única pista que ve el usuario en la app.
-- anyrun (GTK4) reemplazó a wofi (GTK3): el CSS de GTK4 soporta text-transform,
-- que el design system Freeride Bold necesita para los rótulos en mayúscula.
-- wofi sigue instalado y temeado como respaldo (`wofi --show drun`).
-- Con la barra de Quickshell el launcher sale del notch (LauncherView.qml); si no, anyrun.
if QS_BAR then
    hl.bind(mainMod .. " + SPACE",  hl.dsp.exec_cmd("qs ipc call launcher toggle"),                                  { description = "Lanzador de aplicaciones (en el notch)" })
else
    hl.bind(mainMod .. " + SPACE",  hl.dsp.exec_cmd("anyrun"),                                                       { description = "Lanzador de aplicaciones (estilo Spotlight)" })
end
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd("alacritty"),                                                        { description = "Abrir terminal (Alacritty)" })
-- hyprfm (explorador propio): si su plugin está cargado alterna la ventana; si no, la abre.
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd([[sh -c "hyprctl dispatch 'hl.plugin.hyprfm.toggle()' 2>/dev/null | grep -qx ok || $HOME/.local/bin/hyprfm"]]), { description = "Explorador de archivos (hyprfm)" })
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd("dolphin"),                                                       { description = "Explorador de archivos (Dolphin)" })
-- SUPER+N: dashboard de Quickshell (calendario, medios, audio, toggles, historial)
-- o el centro de control de swaync en modo legacy.
if QS then
    hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd("qs ipc call wallpaper toggle"),                              { description = "Selector de wallpaper (Quickshell)" })
    hl.bind(mainMod .. " + ESCAPE", hl.dsp.exec_cmd("qs ipc call session toggle"),                                  { description = "Menú de sesión (bloquear, suspender, salir, reiniciar, apagar)" })
    hl.bind(mainMod .. " + N",  hl.dsp.exec_cmd("qs ipc call dashboard toggle"),                                     { description = "Abrir dashboard y notificaciones" })
else
    hl.bind(mainMod .. " + N",  hl.dsp.exec_cmd("swaync-client -t -sw"),                                             { description = "Abrir centro de notificaciones" })
end
if QS_BAR then
    hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("systemctl --user restart quickshell"), { description = "Reiniciar la barra (Quickshell)" })
else
    hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("bash -c 'killall -q waybar; setsid waybar >/dev/null 2>&1 &'"), { description = "Reiniciar la barra (waybar)" })
end

-- Window Management
hl.bind(mainMod .. " + Q",         hl.dsp.window.close(),                          { description = "Cerrar ventana" })
hl.bind(mainMod .. " + W",         hl.dsp.window.close(),                          { description = "Cerrar ventana" })
hl.bind(mainMod .. " + ALT + Q",   hl.dsp.exit(),                                  { description = "Cerrar sesión de Hyprland" })
hl.bind(mainMod .. " + V",         hl.dsp.window.float({ action = "toggle" }),     { description = "Alternar ventana flotante" })
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen(),                     { description = "Pantalla completa" })
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Maximizar (ocupa el espacio, deja barra y márgenes)" })
hl.bind(mainMod .. " + M",         hl.dsp.window.move({ workspace = "special" }),  { description = "Minimizar (mover al workspace especial)" })
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.workspace.toggle_special(),             { description = "Mostrar/ocultar ventanas minimizadas" })
hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo(),                         { description = "Alternar pseudo-tiling (dwindle)" })
hl.bind(mainMod .. " + J",         hl.dsp.layout("togglesplit"),                   { description = "Alternar orientación de división (dwindle)" })
hl.bind(mainMod .. " + SHIFT + RETURN", hl.dsp.window.pin(),                       { description = "Fijar la ventana encima de todo (sólo flotantes)" })
hl.bind(mainMod .. " + C",         hl.dsp.window.center(),                         { description = "Centrar la ventana flotante" })

-- Grupos (ventanas en pestañas, apiladas en el mismo tile). El aspecto de la barra
-- de pestañas lo pone el TEMA (bloque `group` de themes/*.lua), igual que hyprbars:
-- acá sólo viven los binds.
--
-- Flujo: SUPER+G convierte el tile en grupo (de una sola pestaña). Con group.auto_group
-- en true —el default— cada ventana NUEVA que abra ahí entra sola como pestaña. Para
-- meter una ventana que YA existe hay que empujarla contra el grupo: eso es
-- SUPER+ALT+SHIFT+flecha, que sigue el mismo lenguaje direccional del resto de los binds.
hl.bind(mainMod .. " + G",         hl.dsp.group.toggle(),                          { description = "Convertir el tile en grupo de pestañas (y deshacerlo)" })
hl.bind(mainMod .. " + ALT + TAB", hl.dsp.group.next(),                            { description = "Siguiente pestaña del grupo" })
hl.bind(mainMod .. " + ALT + SHIFT + TAB", hl.dsp.group.prev(),                    { description = "Pestaña anterior del grupo" })
hl.bind(mainMod .. " + SHIFT + G", hl.dsp.window.move({ out_of_group = true }),     { description = "Sacar la ventana del grupo" })

hl.bind(mainMod .. " + ALT + SHIFT + left",  hl.dsp.window.move({ into_group = "l" }), { description = "Meter la ventana al grupo de la izquierda" })
hl.bind(mainMod .. " + ALT + SHIFT + right", hl.dsp.window.move({ into_group = "r" }), { description = "Meter la ventana al grupo de la derecha" })
hl.bind(mainMod .. " + ALT + SHIFT + up",    hl.dsp.window.move({ into_group = "u" }), { description = "Meter la ventana al grupo de arriba" })
hl.bind(mainMod .. " + ALT + SHIFT + down",  hl.dsp.window.move({ into_group = "d" }), { description = "Meter la ventana al grupo de abajo" })

-- Window Switching con miniaturas: SUPER+TAB abre el overview de hyprexpo (grid de
-- ventanas con thumbnails vivos, nav por teclado vía el submap "hyprexpo" de abajo).
-- Por qué NO hyprswitch: su GUI exige un `submap hyprswitch-XXXXX` para capturar TAB
-- con el overlay abierto, y el plugin Lua intercepta ese dispatch del socket y lo
-- arma sin comillas (`hl.dispatch(submap hyprswitch-30129)`) → error de sintaxis Lua
-- → el GUI no inicia. El bug es del bridge Lua de Hyprland (no comilla args del path
-- socket→Lua), NO de hyprswitch. Retesteado 2026-07-17 con pkg 4.0.1-1 (rebuild, binario
-- sigue siendo código 4.0.0): mismo error exacto. No arreglable por bump de hyprswitch;
-- necesita fix upstream Hyprland o config .conf ini. hyprexpo SÍ funciona
-- porque entra al submap internamente en C, no vía dispatch de socket.
hl.bind(mainMod .. " + TAB", function()
    hl.plugin.hyprexpo.expo("toggle")
end, { description = "Vista de ventanas (hyprexpo)" })
hl.bind(mainMod .. " + SHIFT + TAB", function()
    hl.plugin.hyprexpo.expo("toggle")
end, { description = "Vista de ventanas (hyprexpo)" })

-- Mission Control: grid de todos los workspaces (plugin hyprexpo, fork sandwichfarm).
-- Bajo config Lua el dispatcher se llama como función: hl.plugin.hyprexpo.expo("toggle")
-- (NO el `hyprexpo:expo` de sintaxis ini, ni exec_raw). Documentado en el README del fork.
hl.bind(mainMod .. " + grave", function()
    hl.plugin.hyprexpo.expo("toggle")
end, { description = "Mission Control: todos los workspaces (hyprexpo)" })

-- Keynav del overview: el plugin entra al submap "hyprexpo" al abrir y hace reset
-- al cerrar (internamente en C, por eso SÍ funciona bajo config Lua vía define_submap;
-- un `submap =` de hyprland.conf no lo cargaría). Teclas activas solo con overview abierto.
hl.define_submap("hyprexpo", function()
    hl.bind("left",   function() hl.plugin.hyprexpo.kb_focus("left")  end)
    hl.bind("right",  function() hl.plugin.hyprexpo.kb_focus("right") end)
    hl.bind("up",     function() hl.plugin.hyprexpo.kb_focus("up")    end)
    hl.bind("down",   function() hl.plugin.hyprexpo.kb_focus("down")  end)
    hl.bind("h",      function() hl.plugin.hyprexpo.kb_focus("left")  end)  -- vim
    hl.bind("l",      function() hl.plugin.hyprexpo.kb_focus("right") end)
    hl.bind("k",      function() hl.plugin.hyprexpo.kb_focus("up")    end)
    hl.bind("j",      function() hl.plugin.hyprexpo.kb_focus("down")  end)
    hl.bind("return", function() hl.plugin.hyprexpo.kb_confirm()      end)
    hl.bind("escape", function() hl.plugin.hyprexpo.expo("cancel")    end)
    hl.bind("1",      function() hl.plugin.hyprexpo.kb_selecti(1)  end)
    hl.bind("2",      function() hl.plugin.hyprexpo.kb_selecti(2)  end)
    hl.bind("3",      function() hl.plugin.hyprexpo.kb_selecti(3)  end)
    hl.bind("4",      function() hl.plugin.hyprexpo.kb_selecti(4)  end)
    hl.bind("5",      function() hl.plugin.hyprexpo.kb_selecti(5)  end)
    hl.bind("6",      function() hl.plugin.hyprexpo.kb_selecti(6)  end)
    hl.bind("7",      function() hl.plugin.hyprexpo.kb_selecti(7)  end)
    hl.bind("8",      function() hl.plugin.hyprexpo.kb_selecti(8)  end)
    hl.bind("9",      function() hl.plugin.hyprexpo.kb_selecti(9)  end)
    hl.bind("0",      function() hl.plugin.hyprexpo.kb_selecti(10) end)
end)

-- Window Rules

-- Diálogos modales (confirmar descarga, confirmar borrado, selectores de archivo del portal):
-- sin esto dwindle los tilea y reparte el espacio, encogiendo las ventanas hermanas de golpe.
-- `modal` viene del protocolo xdg-dialog-v1, así que cubre GTK y Qt/KDE sin depender de
-- class/title (que cambian con el idioma).
hl.window_rule({
    name  = "float-modal-dialogs",
    match = { modal = true },
    float = true,
})

hl.window_rule({
    name  = "fullscreen-no-border", -- Remove borders in fullscreen mode
    match = { fullscreen = true },

    border_size = 0,
})

-- Opacidad: apps donde la transparencia estorba (video/imagen/juego) van 100% opacas.
-- Sin esto el texto sobre translúcido "sangra" y el video muestra artefactos de blur.
hl.window_rule({
    name  = "opaque-media",
    match = { class = "^(mpv|vlc|org.kde.gwenview|Gimp|steam_app_.*|gamescope)$" },
    opacity = "1.0 1.0", -- activa inactiva; absoluto, ignora el active/inactive_opacity global
})

-- Tearing en juegos (requiere general.allow_tearing = true). `immediate` permite que
-- el juego presente sin esperar al vsync del compositor -> latencia de input mínima.
-- Steam asigna la clase steam_app_<id> a cada juego; gamescope cubre los lanzados con él.
hl.window_rule({
    name  = "tearing-steam-games",
    match = { class = "^steam_app_.*$" },
    immediate = true,
})
hl.window_rule({
    name  = "tearing-gamescope",
    match = { class = "^gamescope$" },
    immediate = true,
})

-- Mixxx: waveform sin esperar al vsync del compositor (menos atraso visual al scratchear).
-- Ojo: Hyprland solo hace tearing en ventanas fullscreen -> usar F11 en Mixxx.
hl.window_rule({
    name  = "tearing-mixxx",
    match = { class = "^org\\.mixxx\\.Mixxx$" },
    immediate = true,
})

-- Google Chrome Tweaks
hl.window_rule({
    name  = "google-chrome-tweaks",
    match = { class = "google-chrome" },
    -- Usamos snake_case para los campos en la API de Lua 0.55
    suppress_event = "maximize minimize",
    -- El campo correcto según el ejemplo de Hyprland es 'float'
    float = false,
})

-- Focus and Movement
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }),  { description = "Mover el foco a la izquierda" })
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Mover el foco a la derecha" })
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }),    { description = "Mover el foco hacia arriba" })
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }),  { description = "Mover el foco hacia abajo" })

-- Resizing windows (repeatable while held)
hl.bind(mainMod .. " + ALT + right", hl.dsp.window.resize({ x = 20,  y = 0,   relative = true }), { repeating = true, description = "Ensanchar ventana" })
hl.bind(mainMod .. " + ALT + left",  hl.dsp.window.resize({ x = -20, y = 0,   relative = true }), { repeating = true, description = "Estrechar ventana" })
hl.bind(mainMod .. " + ALT + up",    hl.dsp.window.resize({ x = 0,   y = -20, relative = true }), { repeating = true, description = "Reducir la altura de la ventana" })
hl.bind(mainMod .. " + ALT + down",  hl.dsp.window.resize({ x = 0,   y = 20,  relative = true }), { repeating = true, description = "Aumentar la altura de la ventana" })

-- Workspaces 1-10 (workspace 10 → tecla 0, convención macOS)
local function ws_key(i) return i == 10 and "0" or tostring(i) end

for i = 1, 10 do
    hl.bind(mainMod .. " + " .. ws_key(i), hl.dsp.focus({ workspace = i }), { description = "Ir al workspace " .. i })
end

-- Move active window to a workspace
for i = 1, 10 do
    hl.bind(mainMod .. " + SHIFT + " .. ws_key(i), hl.dsp.window.move({ workspace = i }), { description = "Mover la ventana al workspace " .. i })
end

-- Move active window within the layout
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }),  { description = "Mover la ventana a la izquierda" })
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }), { description = "Mover la ventana a la derecha" })
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }),    { description = "Mover la ventana hacia arriba" })
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }),  { description = "Mover la ventana hacia abajo" })

-- Move focus between monitors
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.focus({ monitor = "l" }), { description = "Foco al monitor de la izquierda" })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.focus({ monitor = "r" }), { description = "Foco al monitor de la derecha" })

-- Scroll through existing workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Multimedia keys (teclado Fn+Vol y dial Bose PC Desktop Controller, ambos emiten XF86Audio*)
-- quickshell: wpctl sólo ajusta y el OSD lo dibuja Quickshell al ver el cambio en
-- PipeWire (-l 1.0 = tope en 100 %). legacy: swayosd-client ajusta Y muestra el OSD
-- (--max-volume 100, mismo tope).
local vol = QS and {
    up      = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+",
    down    = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
    mute    = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    micmute = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle",
} or {
    up      = "swayosd-client --max-volume 100 --output-volume raise",
    down    = "swayosd-client --output-volume lower",
    mute    = "swayosd-client --output-volume mute-toggle",
    micmute = "swayosd-client --input-volume mute-toggle",
}
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(vol.up),      { repeating = true, locked = true, description = "Subir volumen" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(vol.down),    { repeating = true, locked = true, description = "Bajar volumen" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(vol.mute),    { locked = true, description = "Silenciar/activar salida de audio" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(vol.micmute), { locked = true, description = "Silenciar/activar micrófono" })

-- Screenshots: scripts/capture.sh (grim + slurp + satty) guarda en ~/Imágenes/Capturas,
-- copia al portapapeles y avisa con miniatura y acciones Abrir / Carpeta.
local capture = os.getenv("HOME") .. "/.config/hypr/scripts/capture.sh"
hl.bind("Print",                hl.dsp.exec_cmd(capture .. " screen"),      { description = "Captura del monitor enfocado" })
hl.bind("SHIFT + Print",        hl.dsp.exec_cmd(capture .. " area"),        { description = "Captura de una región" })
hl.bind("ALT + Print",          hl.dsp.exec_cmd(capture .. " window"),      { description = "Captura de la ventana enfocada" })
hl.bind(mainMod .. " + Print",  hl.dsp.exec_cmd(capture .. " area edit"),   { description = "Captura de región para anotar (satty)" })
hl.bind("CTRL + Print",         hl.dsp.exec_cmd(capture .. " text"),        { description = "Copiar texto de una región (OCR)" })
hl.bind("CTRL + SHIFT + Print", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/record.sh area"), { description = "Grabar una región (repetir para detener)" })
hl.bind(mainMod .. " + F1", hl.dsp.exec_cmd("qs ipc call keys toggle"), { description = "Ayuda: lista de atajos (Quickshell)" })
if QS then
    hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("qs ipc call capture toggle"), { description = "Menú de captura (Quickshell)" })
    hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("qs ipc call home toggle"), { description = "Panel Inicio: carpeta personal, juegos y ocultos" })
end

-- Portapapeles: cliphist guarda el historial (watchers en el bloque de arranque).
-- Con la barra de Quickshell se abre en el notch (LauncherView, modo Portapapeles:
-- pega, previsualiza imágenes, borra); si no, el picker de wofi de siempre.
if QS_BAR then
    hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call launcher clip"), { description = "Historial del portapapeles (notch)" })
else
    hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd(
        [[sh -c 'cliphist list | wofi --dmenu --prompt "Portapapeles" | cliphist decode | wl-copy']]
    ), { description = "Historial del portapapeles (cliphist)" })
end

-- Bloqueo manual de pantalla: Lock.qml de Quickshell; si qs no corre (modo legacy o
-- caído) el ipc falla y cae a hyprlock. El auto lo dispara hypridle con el mismo comando.
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("qs ipc call lock lock || hyprlock"), { description = "Bloquear pantalla (Quickshell; hyprlock de respaldo)" })

-- Color picker: elige un pixel y copia el hex al portapapeles.
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(
    [[sh -c 'hyprpicker -a']]
), { description = "Cuentagotas de color (hyprpicker, copia hex)" })

-- #######################################################################################
-- PLUGINS CONFIGURATION
-- #######################################################################################

hl.permission("/usr/bin/hyprpm", "plugin", "allow")

-- La configuración de plugins vive en el TEMA activo, no acá: cada tema define
-- sus propias alturas, fuentes y colores de hyprbars/hyprexpo/borders-plus-plus.
-- Ver ~/.config/hypr/themes/*.lua y la carga al final de este archivo.

-- hypr-ajustes: binds creados desde la app (keybindings.json)
package.path = os.getenv("HOME") .. "/.config/hypr/?/init.lua;" .. package.path
require("settings").keybindings(hl)
require("settings").monitors(hl)
require("settings").workspaces(hl) -- reglas workspace→monitor desde workspaces.json
require("settings").appearance(hl) -- look & feel desde appearance.json (sobreescribe los defaults de arriba)
require("settings").animations(hl) -- animaciones individuales desde animations.json (sobreescribe las de arriba)

-- ####################################################################################
-- TEMA ACTIVO
-- ####################################################################################
-- theme-active.lua es un symlink a themes/<tema>.lua; lo mueve scripts/theme.sh.
-- Va AL FINAL a propósito: appearance.json es compartido entre temas y trae la
-- forma del anterior, así que el tema tiene que correr después para ganarle
-- rounding/border_size/blur.
--
-- pcall + guards, misma filosofía que el loader de settings: la sesión NUNCA debe
-- depender de que este archivo exista o sea válido. Sin tema → defaults de arriba.
local SOFT_BTNS = false   -- true si el bloque de ventanas suaves pone los semáforos (ver abajo)
local ok, theme = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/theme-active.lua")
if ok and type(theme) == "table" and type(theme.apply) == "function" then
    -- Modo soft: los botones de hyprbars del tema se silencian mientras corre el tema;
    -- los pone el bloque "ventanas suaves" de abajo. Si el plugin no deja pisar la
    -- función, SOFT_BTNS queda false y se conservan los del tema (nunca duplicados).
    local SOFT_WIN = QS and (SHELL_CFG.shape == "soft" or SHELL_CFG.shape == "hud")
    local real_add = nil
    if SOFT_WIN then pcall(function() real_add = hl.plugin.hyprbars.add_button end) end
    local noop = function() end
    if real_add then
        SOFT_BTNS = pcall(function() hl.plugin.hyprbars.add_button = noop end)
                    and hl.plugin.hyprbars.add_button == noop
    end
    theme.apply(hl)
    if real_add and SOFT_BTNS then pcall(function() hl.plugin.hyprbars.add_button = real_add end) end
end

-- Color dinámico (shell.json color: dynamic, lo prende `shell-mode.sh color dynamic`):
-- el borde activo y el de los grupos toman el accent2 de settings/dynamic.json, la
-- paleta que scripts/wallpaper-palette.py saca del wallpaper. Va después del tema
-- para ganarle. Sólo el borde: hyprbars y el resto del chrome siguen en el tema.
if QS and SHELL_CFG.color == "dynamic" then
    local dyn = settings.load("dynamic", {})
    if type(dyn.accent2) == "string" and dyn.accent2:match("^#%x%x%x%x%x%x$") then
        local c = "rgba(" .. dyn.accent2:sub(2) .. "ff)"
        hl.config({
            general = { ["col.active_border"] = c },
            group   = { ["col.border_active"] = c },
        })
    end
end

-- ── Ventanas suaves (shell.json shape: soft) ──────────────────────────────────────
-- Mismo lenguaje que el dock y la barra de Quickshell (shapes.json _soft): squircle
-- de 14 px, borde de 1 px, sombra difusa hacia abajo en vez de la dura desplazada, y
-- hyprbars como barra de 32 px con semáforos a la izquierda y título centrado.
-- Colores: los del tema, o los de dynamic.json con color dinámico (como Quickshell).
-- Cada config en su pcall: una clave que el fork no conozca no tumba el resto.
-- Respaldo: hyprland.lua.bak-claude-bars
if QS and SHELL_CFG.shape == "soft" then pcall(function()   -- nada de acá adentro puede tumbar la config
    local function try(f) pcall(f) end
    local function hex(h, a) return "rgba(" .. h:sub(2) .. (a or "ff") .. ")" end
    local dyn = SHELL_CFG.color == "dynamic" and settings.load("dynamic", {}) or {}
    local ok_dyn = type(dyn.surface) == "string" and dyn.surface:match("^#%x%x%x%x%x%x$")
                   and type(dyn.text) == "string" and dyn.text:match("^#%x%x%x%x%x%x$")
    -- Superficie y tinta de la barra: dinámicas si hay, si no las del tema (theme.css).
    local surface, ink, muted
    if ok_dyn then
        surface, ink, muted = dyn.surface, dyn.text, dyn.text_muted or dyn.text
    else
        -- Sin dynamic.json: tonos neutros (tu Hyprland no expone `io` para leer theme.css).
        surface, ink, muted = "#FFFFFF", "#0F172A", "#475569"
    end
    local r, g, b = tonumber(surface:sub(2, 3), 16), tonumber(surface:sub(4, 5), 16), tonumber(surface:sub(6, 7), 16)
    local light = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255 > 0.5

    try(function() hl.config({ decoration = {
        rounding = 14,
        shadow = {
            enabled = true, sharp = false,
            range = 28, render_power = 3, offset = "0 8",
            color          = light and "rgba(0000002e)" or "rgba(00000073)",
            color_inactive = light and "rgba(00000014)" or "rgba(00000040)",
        },
    } }) end)
    -- Squircle (curvatura continua, como el dock). Hyprland >= 0.47; si no existe, queda el radio común.
    try(function() hl.config({ decoration = { rounding_power = 2.6 } }) end)
    -- Borde de 1 px: el activo conserva su color (tema o accent2 dinámico); el inactivo
    -- es la tinta al 12 %, igual que el borde de las islas.
    try(function() hl.config({ general = { border_size = 1, ["col.inactive_border"] = hex(ink, "1f") } }) end)
    try(function() hl.config({ group = { groupbar = { rounding = 8, height = 22, gaps_in = 4, gaps_out = 4 } } }) end)

    if has_plugin("hyprbars") then try(function() hl.config({ plugin = { hyprbars = {
        bar_height    = 32,
        bar_color     = hex(surface),
        col           = { text = hex(ink) },
        bar_text_size = 12,
        bar_text_align = "center",
        bar_padding   = 14,
        bar_button_padding = 8,
        bar_buttons_alignment = "left",
        bar_part_of_window = true,          -- la barra comparte el radio de la ventana
        bar_precedence_over_border = true,  -- el borde de 1 px la rodea, no la corta
        icon_on_hover = true,               -- semáforos lisos; el glifo aparece al pasar
        inactive_button_color = hex(muted, "59"),
    } } }) end) end

    -- Semáforos (cerrar, minimizar al special de SUPER+M, pantalla completa).
    if SOFT_BTNS then
        local glyph = light and "rgba(0000008c)" or "rgba(000000a6)"
        try(function() hl.plugin.hyprbars.add_button({ bg_color = "rgba(ff5f57ff)", fg_color = glyph, size = 13, icon = "󰅖",
            action = "hyprctl dispatch 'hl.dsp.window.close()'" }) end)
        try(function() hl.plugin.hyprbars.add_button({ bg_color = "rgba(febc2eff)", fg_color = glyph, size = 13, icon = "󰍴",
            action = [[hyprctl dispatch 'hl.dsp.window.move({ workspace = "special" })']] }) end)
        try(function() hl.plugin.hyprbars.add_button({ bg_color = "rgba(28c840ff)", fg_color = glyph, size = 13, icon = "󰊓",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'" }) end)
    end
end) end

-- ── Ventanas HUD claro (shell.json shape: hud) ─────────────────────────────────────
-- Par de la capa _hud de Quickshell: rectas (rounding 0), borde de 2 px ámbar en la
-- activa y gris estructural en las inactivas, sombra de elevación 0 12 32 slate,
-- hyprbars de 28 px con título a la izquierda y botones neutros sólo glifo (sin
-- semáforos). Movimiento seco, sin rebote. Todo en pcall: nada de acá puede tumbar
-- la config. Respaldo: hyprland.lua.bak-claude-hud
if QS and SHELL_CFG.shape == "hud" then pcall(function()
    local function try(f) pcall(f) end
    local function hex(h, a) return "rgba(" .. h:sub(2) .. (a or "ff") .. ")" end
    local function okc(v) return type(v) == "string" and v:match("^#%x%x%x%x%x%x$") and v or nil end
    -- Paleta fija de hud (settings/hud_palette.json, la misma que lee Tokens.qml): pisa
    -- al tema y al color dinámico, así el chrome de las ventanas y Quickshell coinciden.
    -- hud_active.json: paleta efectiva que escribe Tokens.qml (sigue al tema, al
    -- wallpaper o a la fija, según hud_palette.json `source`). Si todavía no existe,
    -- hud_palette.json; si tampoco, los valores claros de abajo.
    local pal = settings.load("hud_active", {})
    if type(pal) ~= "table" or not okc(pal.surface) then pal = settings.load("hud_palette", {}) end
    if type(pal) ~= "table" then pal = {} end
    local light = pal.light ~= false
    local bg      = okc(pal.bg) or "#EEF1F5"
    local surface = okc(pal.surface) or "#FFFFFF"
    local ink     = okc(pal.text) or "#0F172A"
    local muted   = okc(pal.text_muted) or "#475569"
    local border  = okc(pal.border) or "#CBD5E1"
    local accent  = okc(pal.accent) or "#D97706"
    local shadow  = okc(pal.shadow) or "#0F172A"
    try(function() hl.config({ misc = { background_color = "rgb(" .. bg:sub(2) .. ")" } }) end)

    try(function() hl.config({ decoration = {
        rounding = 0,
        shadow = {
            enabled = true, sharp = false,
            range = 32, render_power = 3, offset = "0 12",
            -- claro: 0 12 32 slate al 14 % (inactivas la mitad); oscuro: negro al 45/25 %.
            color          = light and hex(shadow, "24") or hex(shadow, "73"),
            color_inactive = light and hex(shadow, "12") or hex(shadow, "40"),
        },
    } }) end)
    try(function() hl.config({ general = {
        border_size = 2,
        ["col.active_border"]   = hex(accent),
        ["col.inactive_border"] = hex(border),
    } }) end)
    try(function() hl.config({ group = {
        ["col.border_active"]   = hex(accent),
        ["col.border_inactive"] = hex(border),
        groupbar = { rounding = 0, height = 20, gradients = false },
    } }) end)

    if has_plugin("hyprbars") then try(function() hl.config({ plugin = { hyprbars = {
        bar_height    = 28,
        bar_color     = hex(surface),
        col           = { text = hex(ink) },
        bar_text_size = 11,
        bar_text_align = "left",
        bar_padding   = 12,
        bar_button_padding = 6,
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
        icon_on_hover = false,
    } } }) end) end

    -- Botones neutros: sin fondo (círculo transparente), glifo en tinta. Primero el de
    -- cerrar: con alineación derecha queda en la punta.
    if SOFT_BTNS then
        local clear, glyph = "rgba(00000000)", hex(ink, "cc")
        try(function() hl.plugin.hyprbars.add_button({ bg_color = clear, fg_color = glyph, size = 16, icon = "󰅖",
            action = "hyprctl dispatch 'hl.dsp.window.close()'" }) end)
        try(function() hl.plugin.hyprbars.add_button({ bg_color = clear, fg_color = glyph, size = 16, icon = "󰊓",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'" }) end)
        try(function() hl.plugin.hyprbars.add_button({ bg_color = clear, fg_color = hex(muted), size = 16, icon = "󰍴",
            action = [[hyprctl dispatch 'hl.dsp.window.move({ workspace = "special" })']] }) end)
    end

    -- Movimiento seco: sale rápido y frena sin pasarse.
    try(function() hl.curve("hudOut", { type = "bezier", points = { { 0.25, 1 }, { 0.5, 1 } } }) end)
    try(function() hl.curve("hudIn",  { type = "bezier", points = { { 0.5, 0 },  { 0.75, 0 } } }) end)
    -- OJO: en Hyprland `speed` es la DURACIÓN en décimas de segundo (más alto = más
    -- lento): 2.2 = 220 ms. Todo corto: el movimiento informa, no se hace esperar.
    try(function() hl.animation({ leaf = "windowsIn",   enabled = true, speed = 2.2, bezier = "hudOut", style = "popin 88%" }) end)
    try(function() hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.6, bezier = "hudIn",  style = "popin 92%" }) end)
    try(function() hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.5, bezier = "hudOut" }) end)
    try(function() hl.animation({ leaf = "fadeIn",      enabled = true, speed = 2,   bezier = "hudOut" }) end)
    try(function() hl.animation({ leaf = "fadeOut",     enabled = true, speed = 1.5, bezier = "hudIn" }) end)
    try(function() hl.animation({ leaf = "border",      enabled = true, speed = 2,   bezier = "hudOut" }) end)
    try(function() hl.animation({ leaf = "layersIn",    enabled = true, speed = 2,   bezier = "hudOut", style = "popin 94%" }) end)
    try(function() hl.animation({ leaf = "layersOut",   enabled = true, speed = 1.5, bezier = "hudIn",  style = "fade" }) end)
    try(function() hl.animation({ leaf = "workspaces",  enabled = true, speed = 3,   bezier = "hudOut", style = "slidefade 20%" }) end)

    -- Cambio de foco (hyprfocus): destello corto en vez del shrink de algunos temas
    -- (parkrat, kilroy, freeride, valle-nevado), que con speed 9/7 tardaba ~1 s.
    -- Leaves sólo si el plugin está cargado (mismo guard que arriba).
    if has_plugin("hyprfocus") then try(function() hl.config({ plugin = { hyprfocus = {
        keyboard_focus_animation = "flash",
        mouse_focus_animation    = "flash",
    } } }) end) end
    for _, p in ipairs(hl.get_loaded_plugins()) do
        if p.name == "hyprfocus" then
            try(function() hl.animation({ leaf = "hyprfocusIn",  enabled = true, speed = 1.2, bezier = "hudOut" }) end)
            try(function() hl.animation({ leaf = "hyprfocusOut", enabled = true, speed = 1.8, bezier = "hudIn" }) end)
        end
    end

    -- hyprmosaic (plugin propio, ~/.config/hypr/plugins/hyprmosaic): las ventanas se
    -- arman en mosaico al abrirse. Sólo si está cargado; destello = acento de la paleta.
    -- Con el mosaico, la apertura de Hyprland queda en un fundido corto (sin zoom
    -- encima). El plugin hace reloadConfig al cargar, así que esto corre también ahí.
    for _, p in ipairs(hl.get_loaded_plugins()) do
        if p.name == "hyprmosaic" then
            try(function() hl.config({ plugin = { hyprmosaic = {
                enabled  = true,
                duration = 480,
                cell     = 36,
                spread   = 0.55,
                flash    = 0.85,
                col      = { flash = hex(accent) },
                on_focus       = true,   -- pulso al cambiar de foco con el teclado (SUPER+flechas)
                focus_duration = 260,
                focus_scale    = 0.4,
                close          = true,       -- al cerrar: las baldosas salen disparadas
                close_style    = "explode",  -- o "implode": absorbidas hacia el centro
                close_duration = 420,
                close_distance = 260,
                close_cell     = 44,
            } } }) end)
            -- el cierre lo dibuja el plugin: el desvanecido propio de Hyprland se apaga
            -- (si no, se vería la ventana entera desvaneciéndose encima de la explosión)
            try(function() hl.animation({ leaf = "fadeOut", enabled = false }) end)
            -- el pulso de mosaico reemplaza al destello de hyprfocus (no dos efectos a la vez)
            if has_plugin("hyprfocus") then try(function() hl.config({ plugin = { hyprfocus = { enable = false } } }) end) end
            try(function() hl.animation({ leaf = "windowsIn", enabled = true, speed = 1.5, bezier = "hudOut", style = "popin 100%" }) end)
        end
    end
end) end

-- Capa "suave" de Quickshell: NO se prende el blur acá. Probado 2026-11-15: con el
-- blur global prendido en un tema que lo apaga (whiteout), hyprbars dejaba la barra
-- de las ventanas translúcida y el título en tinta quedaba sobre la sombra azul o el
-- wallpaper, ilegible. La capa suave usa vidrio sólo en los temas que ya traen blur
-- (shapes.json "glass": goretex-94, parkrat, sub-bass, todos con bar_blur = true);
-- en los demás es opaca.
