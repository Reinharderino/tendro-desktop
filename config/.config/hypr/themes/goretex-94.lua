-- ####################################################################################
-- TEMA: Gore-Tex 94  (shell técnico × bomber noventero — nylon teal, radio sellado)
-- ####################################################################################
-- El primer tema de la casa que abandona el radio 0-4. Una chaqueta técnica de esa
-- época no tiene un solo canto vivo: todo son costuras selladas con radio, cintas
-- reflectantes de 1 mm y nylon que deja pasar la luz sin ser transparente. Nada
-- grita; la marca va bordada chica en la manga.
--
--   bg #0a1416 · surface #102226 · text #e6f2f0 · text_muted #7e9a99
--   accent #ff6b1a (naranjo de seguridad) · accent2 #17c2a4 (nylon) · border #041012
--
-- El BORDE activo es teal, no naranjo: en una prenda la cinta de seguridad es un
-- detalle de la manga, no el color de la tela. El naranjo queda para el botón de
-- cierre y las urgencias.
--
-- Reglas del estilo:
--   rounding 9 en mosaico, 14 en flotantes   <- construcción diferencial: cuerpo y puño
--   border: 2px teal + keyline plata de 1px
--   sombra difusa neutra, sin glow de color
--
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl), para que la forma del tema gane sobre
-- appearance.json (compartido entre temas).

local M = {}

local TEAL     = "rgba(17c2a4ff)" -- nylon: borde activo
local TEAL_OFF = "rgba(1c3a40ff)" -- costura apagada: borde inactivo, 1.5:1 contra el fondo
local NARANJO  = "rgba(ff6b1aff)" -- cinta de seguridad
local PLATA    = "rgba(cfe3e0ff)" -- keyline reflectante
local SURFACE  = "rgba(102226ff)"
local INK      = "rgba(e6f2f0ff)"

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(0a1416)" },

        general = {
            border_size = 2,

            -- El foco lo marcan tres cosas a la vez: color de borde, opacidad y
            -- sombra. Es más redundancia que en los otros temas, y es a propósito:
            -- con radio y superficie translúcida el borde solo no basta para
            -- separar dos ventanas vecinas del mismo color.
            ["col.active_border"]   = TEAL,
            ["col.inactive_border"] = TEAL_OFF,
        },
        decoration = {
            rounding = 9, -- costura sellada; los flotantes suben a 14 (window_rule abajo)

            -- Acá SÍ se puede bajar de 1.0: la sombra es difusa y NEUTRA, así que
            -- el sangrado por detrás de la superficie es un gris, no un tinte de
            -- color. Es la trampa que documenta freeride.lua — Hyprland pinta la
            -- sombra detrás de la ventana entera — y sólo duele con sombra dura
            -- o de color saturado.
            active_opacity   = 0.93,
            inactive_opacity = 0.82,

            shadow = {
                enabled        = true,
                sharp          = false,
                range          = 16,
                render_power   = 3,
                offset         = "0 8", -- caída baja y larga, como tela con peso
                color          = "rgba(00000099)",
                color_inactive = "rgba(00000055)",
            },

            -- Blur encendido: a 0.93 la superficie es translúcida de verdad y el
            -- desenfoque se percibe. 5/2 es barato; subirlo no cambia nada visible
            -- a esta opacidad.
            blur = {
                enabled = true,
                size    = 5,
                passes  = 2,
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
            ["col.border_active"]   = TEAL,
            ["col.border_inactive"] = TEAL_OFF,

            groupbar = {
                enabled             = true,
                height              = 20,
                gradients           = false,
                rounding            = 9,
                render_titles       = true,
                disable_when_only   = true,
                font_family         = "Mona Sans Condensed Medium",
                font_size           = 11,
                font_weight_active  = 700,
                font_weight_inactive = 500,
                text_padding        = 8,
                ["col.active"]      = TEAL,
                ["col.inactive"]    = SURFACE,
                text_color          = SURFACE,
                text_color_inactive = INK,
            },
        },

    })

    local PLUGINS = {
        -- Keyline reflectante. OJO: borders-plus-plus dibuja HACIA AFUERA del
        -- borde de Hyprland (lo documenta freeride.lua), así que este anillo
        -- plata queda por FUERA del trazo teal, no por dentro. Cuesta 1px por
        -- lado, no los 8 que pedían los tres bordes concéntricos que se
        -- descartaron.
        -- natural_rounding = true porque acá SÍ hay esquina que seguir.
        -- Nombre con guiones bajos: la capa Lua reescribe los guiones.
        borders_plus_plus = {
            add_borders      = 1,
            ["col.border_1"] = PLATA,
            border_size_1    = 1,
            natural_rounding = true,
        },

        hyprbars = {
            bar_height    = 24,
            bar_color     = SURFACE,
            col           = { text = INK },
            bar_text_size = 12,
            -- Mona Sans Condensed en peso medio (ttf-mona-sans). hyprbars
            -- acepta UN nombre solo: si se desinstala el paquete cae a la
            -- sans por defecto.
            bar_text_font = "Mona Sans Condensed Medium",
            bar_buttons_alignment = "right",
            bar_blur      = true,
        },

        -- Sin `shrink`: el encoger/agrandar al enfocar es el movimiento que se
        -- aplanó en las animaciones globales. Un flash corto informa igual.
        hyprfocus = {
            enable                   = true,
            keyboard_focus_animation = "flash",
            mouse_focus_animation    = "flash",
        },

        hyprexpo = {
            columns          = 3,
            gaps_in          = 4,
            gaps_out         = 6,
            bg_col           = "rgb(0a1416)",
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

    -- Construcción diferencial: el cuerpo de la prenda y el puño no llevan la
    -- misma costura. Las ventanas en mosaico van a 9 y los diálogos y flotantes
    -- a 14 — más redondos porque son más chicos y el radio se lee en proporción.
    hl.window_rule({
        name  = "goretex-flotantes-mas-redondos",
        match = { float = true },
        rounding = 14,
    })

    -- Botones de hyprbars: cierre naranjo, fullscreen teal. Los dos con tinta
    -- oscura (6.6:1 y 8.4:1); el hueso encima del naranjo da 2.8:1 y no pasa.
    -- Guard: nil hasta que hyprpm carga el plugin; corre en el reload.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = NARANJO,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "󰅖",
            -- Con config Lua, `hyprctl dispatch X` evalúa X como Lua: hay que
            -- pasar un dispatcher Lua, no el keyword legacy.
            action = "hyprctl dispatch 'hl.dsp.window.close()'",
        })
        hl.plugin.hyprbars.add_button({
            bg_color = TEAL,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
        })
    end
end

return M
