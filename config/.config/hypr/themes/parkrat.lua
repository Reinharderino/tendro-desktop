-- ####################################################################################
-- TEMA: Park Rat Neon  (gráfica de park — violeta profundo, lima ácida, magenta)
-- ####################################################################################
-- El primer tema de la casa que ROMPE la regla neo-brutalista de freeride/kilroy:
-- acá la sombra es difusa y hay blur. Es a propósito — la gráfica de park es
-- luminosa, no utilitaria; el borde duro y la sombra a 0 blur eran la firma del
-- otro lenguaje.
--
--   --bg #120c22 · --surface #1c1233 · --ink #f2ecff · --text-muted #a99cc4
--   --accent #c6ff2e (lima) · --accent2 #ff2ea6 (magenta) · --border #000000
--
-- Reglas del estilo:
--   border: 3px solid var(--border)
--   box-shadow: glow de lima + caída oscura   <- CON blur, al revés que kilroy
--   border-radius: 2                          <- apenas, no es cero ni es pill
--
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl), para que la forma del tema gane sobre
-- appearance.json (compartido entre temas).

local M = {}

local BORDER   = "rgba(000000ff)"
local BORDER_I = "rgba(2e2350ff)" -- inactiva: violeta apagado, no negro puro
local ACCENT   = "rgba(c6ff2eff)" -- lima
local ACCENT2  = "rgba(ff2ea6ff)" -- magenta
local SURFACE  = "rgba(1c1233ff)"
local INK      = "rgba(f2ecffff)"

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(120c22)" },

        general = {
            border_size = 3,
            gaps_in  = 6,
            gaps_out = 12,

            -- Acá SÍ se marca el foco con el borde, además del glow: sobre un
            -- fondo violeta oscuro el glow solo no separa bien dos ventanas
            -- vecinas. Es la diferencia con freeride/kilroy, donde el borde era
            -- siempre neutro.
            ["col.active_border"]   = BORDER,
            ["col.inactive_border"] = BORDER_I,
        },
        decoration = {
            rounding = 2,

            -- OJO, la trampa que documenta freeride.lua: Hyprland pinta la
            -- sombra detrás de la ventana ENTERA, no del borde hacia afuera.
            -- Con opacidad < 1 el color de la sombra se trasluce por toda la
            -- superficie. Con la sombra dura de kilroy eso era intolerable; con
            -- un glow difuso el sangrado es un lavado tenue de lima, que es
            -- justamente el look de park. Por eso acá sí se puede bajar de 1.0.
            -- Si se ve sucio, la palanca es esta línea, no la sombra.
            active_opacity   = 0.94,
            inactive_opacity = 0.94,

            shadow = {
                enabled        = true,
                sharp          = false,   -- difusa: la firma de este tema
                range          = 18,
                render_power   = 3,
                offset         = "0 6",
                color          = "rgba(c6ff2e66)", -- glow de lima, no opaco
                color_inactive = "rgba(00000099)",
            },

            -- Blur encendido: con superficie translúcida sí se percibe.
            blur = {
                enabled = true,
                size    = 4,
                passes  = 3,
            },
        },
        -- Grupos (ventanas en pestañas). Los binds viven en hyprland.lua; acá sólo
        -- el aspecto, igual que hyprbars. La pestaña activa es un BLOQUE sólido
        -- del color de foco del tema, sin degradado: el mismo recurso que ya usan
        -- el workspace activo de waybar y la app enfocada del dock.
        -- disable_when_only: con una sola ventana en el grupo la barra no se
        -- dibuja, así una ventana suelta nunca paga chrome que no informa nada.
        -- Si molesta el título duplicado (groupbar + hyprbars), la palanca es
        -- render_titles = false: quedan bloques de color y el título lo pone hyprbars.
        group = {
            ["col.border_active"]   = ACCENT,
            ["col.border_inactive"] = BORDER_I,

            groupbar = {
                enabled             = true,
                height              = 20,
                gradients           = false,
                rounding            = 2,
                render_titles       = true,
                disable_when_only   = true,
                font_family         = "Saira Condensed",
                font_size           = 11,
                font_weight_active  = 700,
                font_weight_inactive = 500,
                text_padding        = 8,
                ["col.active"]      = ACCENT,
                ["col.inactive"]    = SURFACE,
                text_color          = BORDER,
                text_color_inactive = INK,
            },
        },

    })

    local PLUGINS = {
        -- Apagado explícito: los plugins son estado global del compositor, no
        -- se resetean al cambiar de tema. Sin esta línea, venir de freeride o
        -- kilroy deja sus bordes extra pegados acá. Misma trampa que
        -- appearance.json, que ya documenta hyprland.lua.
        -- Nombre con guiones bajos: la capa Lua reescribe los guiones.
        borders_plus_plus = { add_borders = 0 },

        hyprbars = {
            bar_height    = 24,
            bar_color     = SURFACE,
            col           = { text = INK },
            bar_text_size = 12,
            -- Saira Condensed (otf-saira, AUR). hyprbars acepta UN nombre
            -- solo: si se desinstala el paquete esto cae a la sans por
            -- defecto, no a Fira.
            bar_text_font = "Saira Condensed",
            bar_buttons_alignment = "right",
            bar_blur      = true,
        },

        hyprfocus = {
            enable                   = true,
            keyboard_focus_animation = "shrink",
            mouse_focus_animation    = "flash",
            shrink_percentage        = 0.70,
        },

        hyprexpo = {
            columns          = 3,
            gaps_in          = 4,
            gaps_out         = 6,
            bg_col           = "rgb(120c22)",
            workspace_method = "center current",
        },
    }

    -- Opciones de plugins: sólo para los que están cargados. Sin plugin, Hyprland
    -- marca cada clave como "unknown config key" (pasa en una máquina recién
    -- instalada, antes de que hyprpm los compile). En el reload tras `hyprpm
    -- reload` ya están y se aplican.
    do
        local loaded = {}
        for _, p in ipairs(hl.get_loaded_plugins()) do
            loaded[(string.gsub(string.lower(p.name or ""), "[^%w]", ""))] = true
        end
        local plug, any = {}, false
        for name, cfg in pairs(PLUGINS) do
            if loaded[(string.gsub(name, "_", ""))] then plug[name] = cfg; any = true end
        end
        if any then hl.config({ plugin = plug }) end
    end

    -- Terminales más translúcidos que el resto. Medido contra el wallpaper de
    -- park desenfocado (backdrop p95 rgb(46,30,43)): texto #f2ecff sobre
    -- superficie #1c1233 da 15.2:1 incluso a 0.85, muy por encima del 7:1 de
    -- WCAG AAA. La superficie oscura es lo que lo permite — Chrome, con página
    -- blanca, cae bajo 7:1 recién en 0.61 y por eso NO entra en esta regla.
    -- Va acá y no en hyprland.lua porque freeride/kilroy fijan opacidad 1.0 a
    -- propósito (sombra sharp, se trasluce sucia) y una regla global se las
    -- pisaría: el `opacity` de window_rule es absoluto, ignora el del tema.
    hl.window_rule({
        name  = "parkrat-translucent-terminals",
        match = { class = "^(Alacritty|kitty|org\\.kde\\.konsole)$" },
        opacity = "0.85 0.82", -- activa inactiva
    })

    -- Botones de hyprbars: cierre magenta, fullscreen lima. Los dos llevan texto
    -- negro (5.6:1 y 16:1 contra #111111); el hueso encima del magenta da 2.9:1
    -- y no pasa.
    -- Guard: nil hasta que hyprpm carga el plugin; corre en el reload.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = ACCENT2,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "󰅖",
            action = "hyprctl dispatch 'hl.dsp.window.close()'",
        })
        hl.plugin.hyprbars.add_button({
            bg_color = ACCENT,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
        })
    end
end

return M
