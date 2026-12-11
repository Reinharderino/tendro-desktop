-- ####################################################################################
-- TEMA: Whiteout  (niebla total × instrumental — superficie blanca, foco por sombra)
-- ####################################################################################
-- Misma osamenta que freeride.lua (borde 2px, radio 0, sombra DURA desplazada), pero
-- con una regla de foco distinta y propia del tema:
--
--   En luz plana no hay sombras, y sin sombras el terreno desaparece. Lo único que
--   se ve son las balizas, porque son lo único saturado en kilómetros.
--
-- Traducción literal a la ventana:
--   ventana ENFOCADA   -> borde tinta + sombra dura azul
--   ventana SIN FOCO   -> borde #c8d1da (1.4:1 contra el fondo) y CERO sombra
--
-- O sea: la inactiva no se atenúa, se disuelve. Es al revés que freeride, donde el
-- borde es tinta siempre y la sombra sólo cambia de intensidad.
--
--   bg #eef1f3 · surface #ffffff · text #14171a · text_muted #6b7480
--   accent #1a63bd (azul bluebird) · accent2 #d93c05 (baliza) · border #14171a
--
-- El accent2 NO se usa en el chrome de la ventana: es color de baliza y se reserva
-- para lo urgente (notificaciones de swaync). Un botón que se pulsa veinte veces al
-- día no puede tener el color de una alerta.
--
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl), para que la forma del tema gane sobre
-- appearance.json (compartido entre temas).

local M = {}

-- Tokens en formato Hyprland. Un solo lugar donde cambiarlos.
local INK      = "rgba(14171aff)"
local INK_PALE = "rgba(c8d1daff)" -- borde inactivo: gris hielo, casi el fondo
local ACCENT   = "rgba(1a63bdff)" -- azul bluebird
local SURFACE  = "rgba(ffffffff)"
local INK_INV  = "rgba(eef1f3ff)" -- texto sobre superficie invertida

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(eef1f3)" },

        general = {
            border_size = 2,

            -- Acá SÍ cambia el color del borde con el foco, a diferencia de
            -- freeride. Es la mitad del mecanismo; la otra mitad es la sombra.
            ["col.active_border"]   = INK,
            ["col.inactive_border"] = INK_PALE,
        },
        decoration = {
            rounding = 0,

            -- Opacidad 1.0 fija. Hyprland pinta la sombra detrás de la ventana
            -- ENTERA: con la sombra dura, cualquier valor menor la trasluce por
            -- toda la superficie y el blanco sale sucio. Misma trampa que
            -- documenta freeride.lua.
            active_opacity   = 1.0,
            inactive_opacity = 1.0,

            shadow = {
                enabled        = true,
                sharp          = true,
                range          = 6,      -- >= |offset| o la sombra se recorta
                render_power   = 1,
                offset         = "5 5",
                color          = ACCENT,
                -- Totalmente transparente, no un gris tenue: la inactiva pierde
                -- la referencia de profundidad, no la baja de intensidad.
                color_inactive = "rgba(00000000)",
            },

            blur = { enabled = false }, -- nada translúcido que desenfocar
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
            ["col.border_inactive"] = INK_PALE,

            groupbar = {
                enabled             = true,
                height              = 20,
                gradients           = false,
                rounding            = 0,
                render_titles       = true,
                disable_when_only   = true,
                font_family         = "Mona Sans Display Condensed",
                font_size           = 11,
                font_weight_active  = 700,
                font_weight_inactive = 500,
                text_padding        = 8,
                ["col.active"]      = INK,
                ["col.inactive"]    = SURFACE,
                text_color          = INK_INV,
                text_color_inactive = INK,
            },
        },

    })

    local PLUGINS = {
        -- Sin keyline. freeride monta un passepartout blanco para separar la
        -- tarjeta del wallpaper; acá el fondo YA es casi blanco, así que el
        -- anillo no separaría nada y sólo comería 4px por lado.
        -- Nombre con guiones bajos: la capa Lua reescribe los guiones.
        borders_plus_plus = { add_borders = 0 },

        hyprbars = {
            bar_height    = 24,
            bar_color     = SURFACE,
            col           = { text = INK },
            bar_text_size = 12,
            -- Mona Sans Display Condensed (ttf-mona-sans). hyprbars acepta UN
            -- nombre solo: si se desinstala cae a la sans por defecto.
            bar_text_font = "Mona Sans Display Condensed",
            bar_buttons_alignment = "right",
            bar_blur      = false,
        },

        -- Sin `shrink`: el encoger/agrandar al enfocar es justo el movimiento
        -- que se aplanó en las animaciones globales. Un flash corto informa
        -- igual y no deforma la ventana.
        hyprfocus = {
            enable                   = true,
            keyboard_focus_animation = "flash",
            mouse_focus_animation    = "flash",
        },

        hyprexpo = {
            columns          = 3,
            gaps_in          = 4,
            gaps_out         = 6,
            bg_col           = "rgb(eef1f3)",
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

    -- Terminales invertidos: superficie oscura dentro de un escritorio blanco.
    -- Un día entero de blanco puro quema la vista, y el terminal es donde más
    -- rato se mira. #eef1f3 sobre #14171a da 15.9:1.
    -- No hace falta window_rule: la inversión vive entera en los archivos de
    -- color del terminal (alacritty/themes/whiteout.toml y el .colorscheme de
    -- konsole). El borde y la sombra del compositor son los mismos que en
    -- cualquier otra ventana, y sobre superficie oscura se leen igual.

    -- Botones de hyprbars: cierre azul, fullscreen tinta. El naranjo de baliza no
    -- entra acá a propósito (ver cabecera).
    -- Guard: nil hasta que hyprpm carga el plugin; corre en el reload.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = ACCENT,
            fg_color = SURFACE, -- blanco sobre azul: 5.9:1
            size = 15,
            icon = "󰅖",
            -- Con config Lua, `hyprctl dispatch X` evalúa X como Lua: hay que
            -- pasar un dispatcher Lua, no el keyword legacy.
            action = "hyprctl dispatch 'hl.dsp.window.close()'",
        })
        hl.plugin.hyprbars.add_button({
            bg_color = INK,
            fg_color = INK_INV,
            size = 15,
            icon = "",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
        })
    end
end

return M
