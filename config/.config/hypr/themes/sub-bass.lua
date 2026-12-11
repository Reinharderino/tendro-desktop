-- ####################################################################################
-- TEMA: Sub-Bass Whiteroom  (pow profundo × 808 — el límite se disuelve, el peso abajo)
-- ####################################################################################
-- El white room es perder la referencia: entras en polvo profundo, la nieve te tapa
-- entero y no ves nada. No es oscuridad, es que se borra el borde entre tú y el
-- terreno. El 808 va por el mismo lado: no lo oyes, lo sientes, y es todo peso
-- abajo sin nada de brillo.
--
-- Las dos imágenes dan la misma regla: EL LÍMITE SE DISUELVE Y EL PESO ESTÁ DEBAJO.
--
--   bg #04060c · surface #0b1020 · text #e8eeff · text_muted #78859f
--   accent #5b78ff (808) · accent2 #ff4f83 (el pico que satura) · border #0b1020
--
-- El truco central no cuesta un solo ciclo de GPU: el borde INACTIVO es el color de
-- la superficie, y la superficie está a 1.07:1 del fondo. Una ventana sin foco no
-- se atenúa — deja de tener contorno. No existe hasta que la enfocas.
--
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl), para que la forma del tema gane sobre
-- appearance.json (compartido entre temas).

local M = {}

local BASS     = "rgba(5b78ffff)" -- el 808
local CLIP     = "rgba(ff4f83ff)" -- el pico que satura
local SURFACE  = "rgba(0b1020ff)" -- también el borde INACTIVO: ahí está el whiteroom
local INK      = "rgba(e8eeffff)"

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(04060c)" },

        general = {
            border_size = 2,

            -- Gradiente FIJO, no animado. `borderangle` en loop —- un borde
            -- girando eternamente -- es el mismo movimiento ambiente que se
            -- aplanó en las animaciones globales: informa cero y termina
            -- molestando. Acá el barrido ocurre una sola vez, al cambiar el foco,
            -- vía la animación `border` que ya define hyprland.lua.
            -- Forma ESTRUCTURADA, no la cadena "rgba() rgba() 90deg" de hyprlang:
            -- el parser Lua espera { colors = {...}, angle = N }, igual que arma
            -- el gradiente settings/init.lua. Con la cadena legacy no se parsea.
            -- Van dentro de `col` (general.col.active_border), igual que los arma
            -- TendroSettings; sueltas en `general` Hyprland las rechaza.
            col = {
                active_border = {
                    colors = { BASS, CLIP },
                    angle  = 90,
                },
                inactive_border = SURFACE,
            },

            -- Sin referencia visual hace falta aire: si dos ventanas sin contorno
            -- se tocan, se leen como una sola.
            gaps_in  = 8,
            gaps_out = 20,
        },
        decoration = {
            rounding = 3, -- apenas: el canto no debe leerse como objeto

            -- Las DOS iguales, a propósito. La caída de foco la hace el borde, no
            -- la opacidad: bajar la inactiva además del borde sería marcar lo
            -- mismo dos veces y se pierde el efecto de "no existe".
            active_opacity   = 0.90,
            inactive_opacity = 0.90,

            -- El acento no rodea la ventana, la sostiene. offset "0 14" y
            -- render_power alto = la luz cae por debajo, como un cono de
            -- subwoofer visto de perfil. La inactiva va sin sombra: sin borde y
            -- sin peso, desaparece del todo.
            shadow = {
                enabled        = true,
                sharp          = false,
                range          = 24,
                render_power   = 4,
                offset         = "0 14",
                color          = "rgba(5b78ff4d)",
                color_inactive = "rgba(00000000)",
            },

            -- 6/2, no 8/3. A 0.90 de opacidad la diferencia entre 6 y 8 no se
            -- percibe y cuesta un cuarto más. ESTA es la palanca de FPS del tema:
            -- si con muchas ventanas se nota, se baja acá antes que tocar nada más.
            blur = {
                enabled           = true,
                size              = 6,
                passes            = 2,
                new_optimizations = true,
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
            ["col.border_active"]   = BASS,
            ["col.border_inactive"] = SURFACE,

            groupbar = {
                enabled             = true,
                height              = 20,
                gradients           = false,
                rounding            = 3,
                render_titles       = true,
                disable_when_only   = true,
                font_family         = "Mona Sans Display",
                font_size           = 11,
                font_weight_active  = 700,
                font_weight_inactive = 500,
                text_padding        = 8,
                ["col.active"]      = BASS,
                ["col.inactive"]    = "rgba(0b1020ff)",
                text_color          = "rgba(04060cff)",
                text_color_inactive = INK,
            },
        },

    })

    local PLUGINS = {
        -- Apagado explícito: un anillo extra le devolvería a la ventana el
        -- contorno que este tema le quita a propósito. Los plugins son estado
        -- global del compositor y no se resetean al cambiar de tema — sin esta
        -- línea, venir de freeride o gore-tex deja sus bordes pegados acá.
        -- Nombre con guiones bajos: la capa Lua reescribe los guiones.
        borders_plus_plus = { add_borders = 0 },

        hyprbars = {
            bar_height    = 24,
            bar_color     = SURFACE,
            col           = { text = INK },
            bar_text_size = 12,
            -- Mona Sans Display (ttf-mona-sans). hyprbars acepta UN nombre
            -- solo: si se desinstala el paquete cae a la sans por defecto.
            bar_text_font = "Mona Sans Display",
            bar_buttons_alignment = "right",
            bar_blur      = true,
        },

        -- Sin `shrink`: mismo criterio que en los otros dos temas nuevos.
        hyprfocus = {
            enable                   = true,
            keyboard_focus_animation = "flash",
            mouse_focus_animation    = "flash",
        },

        hyprexpo = {
            columns          = 3,
            gaps_in          = 6,
            gaps_out         = 10,
            bg_col           = "rgb(04060c)",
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

    -- Video e imagen: no hace falta regla propia. La global `opaque-media` de
    -- hyprland.lua ya los deja a opacidad 1.0, y el borde activo de este tema es
    -- un gradiente brillante, así que una ventana de mpv enfocada SÍ tiene
    -- contorno. Sin foco no lo tiene — igual que todo lo demás acá, que es el
    -- punto del tema.

    -- Botones de hyprbars: cierre en el pico que satura, fullscreen en el 808.
    -- Los dos con tinta oscura (6.0:1 y 5.0:1).
    -- Guard: nil hasta que hyprpm carga el plugin; corre en el reload.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = CLIP,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "󰅖",
            -- Con config Lua, `hyprctl dispatch X` evalúa X como Lua: hay que
            -- pasar un dispatcher Lua, no el keyword legacy.
            action = "hyprctl dispatch 'hl.dsp.window.close()'",
        })
        hl.plugin.hyprbars.add_button({
            bg_color = BASS,
            fg_color = "rgba(111111ff)",
            size = 15,
            icon = "",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
        })
    end
end

return M
