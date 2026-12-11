-- ####################################################################################
-- TEMA: Kilroy Hazard  (marca de tabla utilitaria — negro mate, amarillo peligro)
-- ####################################################################################
-- Misma osamenta que freeride.lua: borde sólido + sombra DURA desplazada + radio 0.
-- Lo único que cambia es de qué lado del contraste está la superficie: acá la
-- tarjeta es negra (#1a1a18) sobre fondo casi negro (#101010) y el amarillo
-- peligro hace el trabajo que hacía el pistacho.
--
--   --bg #101010 · --surface #1a1a18 · --ink #f4f3ef · --text-muted #9a968c
--   --accent #f2c200 (hazard) · --accent2 #ff5c1f · --border #000000
--
-- Las tres reglas del estilo, sin tocar:
--   border: 3px solid var(--border)
--   box-shadow: 6px 6px 0 var(--accent)    <- dura, sin blur, sin opacidad
--   border-radius: 0
--
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl), para que la forma del tema gane sobre
-- appearance.json (compartido entre temas).

local M = {}

-- Tokens en formato Hyprland. Un solo lugar donde cambiarlos.
local BORDER   = "rgba(000000ff)" -- --border: negro puro, trazo de la tarjeta
local BORDER_I = "rgba(33302bff)" -- ventana inactiva: negro levantado apenas
local ACCENT   = "rgba(f2c200ff)" -- hazard
local ACCENT2  = "rgba(ff5c1fff)"
local SURFACE  = "rgba(1a1a18ff)"
local INK      = "rgba(f4f3efff)"

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(101010)" },

        general = {
            border_size = 3, -- más grueso que freeride: el trazo negro sobre fondo
                             -- negro necesita peso para leerse como trazo

            -- Gaps más apretados que appearance.json (6/10): el tema es
            -- utilitario, las ventanas se tocan casi. Se fijan acá porque
            -- appearance.json es compartido entre temas.
            gaps_in  = 4,
            gaps_out = 8,

            -- Igual criterio que freeride: el foco NO se marca con el color del
            -- borde sino con la sombra amarilla. El borde es siempre negro.
            ["col.active_border"]   = BORDER,
            ["col.inactive_border"] = BORDER_I,
        },
        decoration = {
            rounding = 0, -- cero radios

            -- Opacas: la sombra dura de Hyprland se pinta DETRÁS de la ventana
            -- entera, no del borde hacia afuera. Con opacidad < 1 el amarillo se
            -- trasluce por toda la superficie (mismo problema que en freeride).
            active_opacity   = 1.0,
            inactive_opacity = 1.0,

            shadow = {
                enabled        = true,
                sharp          = true,
                range          = 7,        -- >= |offset| o la sombra se recorta
                render_power   = 1,
                offset         = "6 6",
                color          = ACCENT,
                color_inactive = "rgba(00000066)", -- inactiva: peso negro, sin color
            },

            -- Blur apagado: superficie opaca, sólo costaría GPU.
            blur = {
                enabled = false,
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
                rounding            = 0,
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
        -- Hairline de dibujo técnico: 1px hueso por fuera de los 3px negros.
        -- Kilroy es negro sobre negro (surface #1a1a18, borde #000000) y contra
        -- un wallpaper oscuro el canto de la ventana se pierde. Un solo pelo
        -- claro recorta la silueta sin meter color — el amarillo sigue siendo
        -- exclusivo de la sombra, que es lo que marca el foco.
        -- Uno solo y de 1px a propósito: el tema es utilitario, la keyline
        -- doble de freeride acá sería decoración.
        -- OJO el nombre: la capa Lua reescribe los guiones del plugin a
        -- guiones bajos (`borders-plus-plus` -> `borders_plus_plus`).
        borders_plus_plus = {
            add_borders        = 1,
            ["col.border_1"]   = INK, -- hueso #f4f3ef
            border_size_1      = 1,
            natural_rounding   = false,
        },

        -- Title bar = cabecera de la tarjeta. Negra con texto hueso.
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
            bar_blur      = false,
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
            bg_col           = "rgb(101010)", -- --bg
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

    -- Botones de hyprbars: cierre naranja (accent2), fullscreen amarillo hazard.
    -- El texto va en negro porque los dos acentos son claros (11.2:1 y 6.1:1
    -- contra #111111; al revés no pasarían).
    -- Guard: nil hasta que hyprpm carga el plugin; corre en el reload.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = ACCENT2,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "󰅖",
            -- Con config Lua, `hyprctl dispatch X` evalúa X como Lua: hay que pasar
            -- un dispatcher Lua, no el keyword legacy (killactive/fullscreen).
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
