-- ####################################################################################
-- TEMA: Freeride Bold  (neo-brutalista — superficie blanca, borde tinta, sombra pistacho)
-- ####################################################################################
-- Portado 1:1 del design system de https://tendrolapio.cl/nieve/ (assets/index-*.css):
--
--   --ink #111111 · --surface #ffffff · --bg #f2f4f5 · --bg-alt #e8ebec
--   --accent #7a9e4b · --clear #2a7ad6 · --text-secondary #555 · --text-tertiary #888
--   --dark-card #1c1c1c · --dark-border #333
--
-- Las tres reglas que HACEN el estilo, verbatim del sitio:
--   border: 2px solid var(--ink)
--   box-shadow: 5px 5px 0 var(--accent)     <- dura, sin blur, sin opacidad
--   border-radius: 0                        <- la hoja no tiene un solo radio
--
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl), para que la forma del tema gane sobre
-- appearance.json (compartido entre temas).
--
-- Los colores de borde SÍ se pisan acá, a diferencia de valle-nevado. El design
-- system mapea accent -> borde activo, pero el sitio usa tinta en el borde y el
-- pistacho en la SOMBRA. La paleta que reparte TendroSettings (GTK/Qt/waybar)
-- sigue siendo la del tema; sólo la geometría de la ventana se fija acá.

local M = {}

-- Tokens del sitio en formato Hyprland. Un solo lugar donde cambiarlos.
local INK      = "rgba(111111ff)"
local INK_SOFT = "rgba(888888ff)" -- --text-tertiary: borde de ventana inactiva
local ACCENT   = "rgba(7a9e4bff)"
local CLEAR    = "rgba(2a7ad6ff)"
local SURFACE  = "rgba(ffffffff)"

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(f2f4f5)" },

        general = {
            border_size = 2, -- el sitio usa 2px en todas las tarjetas

            -- Borde tinta siempre; la ventana enfocada se distingue por la sombra
            -- pistacho, no por el color del borde. Mismo criterio que las tarjetas
            -- del sitio, donde el hover cambia la sombra y no el trazo.
            ["col.active_border"]   = INK,
            ["col.inactive_border"] = INK_SOFT,
        },
        decoration = {
            rounding = 0, -- neo-brutalismo: cero radios

            -- Ventanas 100% opacas. Hyprland pinta la sombra DETRÁS de la ventana
            -- entera, no sólo del borde hacia afuera: con el 0.96/0.90 global el
            -- pistacho se traslucía por toda la superficie. No hay opción para
            -- recortar la sombra (`shadow:ignore_window` no existe en 0.56), así
            -- que la opacidad es la palanca. Además el sitio no usa transparencia:
            -- --surface es #ffffff sólido.
            active_opacity   = 1.0,
            inactive_opacity = 1.0,

            -- Sombra dura desplazada = la firma del estilo. `sharp` la deja sin
            -- degradado, que es lo que emula `box-shadow: 5px 5px 0`.
            -- range >= |offset| o la sombra se recorta antes de verse entera.
            shadow = {
                enabled        = true,
                sharp          = true,
                range          = 6,
                render_power   = 1,
                offset         = "5 5",
                color          = ACCENT,
                color_inactive = "rgba(11111133)", -- inactiva: apenas una nota de tinta
            },

            -- Blur apagado: detrás de una superficie blanca opaca no se percibe,
            -- sólo cuesta GPU.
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
            ["col.border_inactive"] = INK_SOFT,

            groupbar = {
                enabled             = true,
                height              = 20,
                gradients           = false,
                rounding            = 0,
                render_titles       = true,
                disable_when_only   = true,
                font_family         = "Barlow Condensed",
                font_size           = 11,
                font_weight_active  = 700,
                font_weight_inactive = 500,
                text_padding        = 8,
                ["col.active"]      = INK,
                ["col.inactive"]    = SURFACE,
                text_color          = SURFACE,
                text_color_inactive = INK,
            },
        },

    })

    local PLUGINS = {
        -- Keyline impresa: 2px de tinta (general.border_size) + 3px de blanco
        -- + 1px de tinta. El anillo blanco es el passepartout de una lámina
        -- montada — separa la tarjeta del wallpaper sin sombra extra.
        -- borders-plus-plus dibuja HACIA AFUERA del borde de Hyprland y apila
        -- sin gap, así que el trazo doble sólo existe si el del medio contrasta:
        -- dos bordes del mismo color se leerían como uno solo más grueso.
        -- No tiene variante active/inactive, así que no compite con la regla
        -- de este tema (el foco lo marca la sombra pistacho, nunca el trazo).
        -- OJO el nombre: la capa Lua reescribe los guiones del plugin a
        -- guiones bajos (`borders-plus-plus` -> `borders_plus_plus`). Con
        -- guiones tira "unknown config key" aunque `hyprctl getoption
        -- plugin:borders-plus-plus:add_borders` sí conozca la opción.
        borders_plus_plus = {
            add_borders        = 2,
            ["col.border_1"]   = SURFACE, -- blanco: el aire de la keyline
            ["col.border_2"]   = INK,
            border_size_1      = 3,
            border_size_2      = 1,
            natural_rounding   = false, -- rounding 0: sin esquinas que seguir
        },

        -- Title bar = la cabecera blanca de la tarjeta.
        hyprbars = {
            bar_height    = 24,
            bar_color     = SURFACE,
            col           = { text = INK },
            bar_text_size = 12,
            bar_text_font = "Barlow Condensed",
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
            bg_col           = "rgb(f2f4f5)", -- --bg del sitio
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

    -- Botones de hyprbars: cierre pistacho acento, fullscreen azul "despejado"
    -- (--clear). Guard: nil hasta que hyprpm carga el plugin; corre en el reload.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = ACCENT,
            fg_color = INK,
            size = 15,
            icon = "󰅖",
            -- Con config Lua, `hyprctl dispatch X` evalúa X como Lua: hay que pasar
            -- un dispatcher Lua, no el keyword legacy (killactive/fullscreen).
            action = "hyprctl dispatch 'hl.dsp.window.close()'",
        })
        hl.plugin.hyprbars.add_button({
            bg_color = CLEAR,
            fg_color = SURFACE,
            size = 15,
            icon = "",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
        })
    end
end

return M
