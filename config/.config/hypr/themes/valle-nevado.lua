-- ####################################################################################
-- TEMA: Valle Nevado  (hip-hop × snowboard — superficies duras, acento rojo)
-- ####################################################################################
-- Cargado por hyprland.lua vía dofile de theme-active.lua, DESPUÉS de
-- require("settings").appearance(hl) para que la forma del tema gane sobre
-- appearance.json (que es compartido entre temas).
--
-- Paleta: los 7 tokens viven en settings/themes.json y TendroSettings los reparte
-- a bordes de Hyprland y a GTK/Qt. Acá va SÓLO lo que el tema no transporta:
-- forma, tipografía y plugins.
--
--   bg #0a0908 · surface #161311 · text #eae6df · text_muted #8a8378
--   accent #ee1e1e · accent2 #ff5a1f · border #221f1b
--
-- Spec: ~/.config/hypr/docs/superpowers/specs/2026-07-26-valle-nevado-rice-design.md

local M = {}

function M.apply(hl)
    hl.config({
        -- Fondo del compositor: lo que se ve DEBAJO de todo (entre workspaces
        -- durante el slide, al arrancar antes del wallpaper, y en el hueco de un
        -- monitor sin ventanas). Sin esto Hyprland usa su #111111 de fabrica, que
        -- en un tema claro es un flash negro en cada cambio de escritorio.
        misc = { background_color = "rgb(0a0908)" },

        general = {
            border_size = 2, -- el handoff pide bordes duros de 1-2px
        },
        decoration = {
            rounding = 0, -- estética sticker/grunge: nada redondeado

            -- Blur apagado: las superficies del handoff van a rgba(9,8,7,0.92) y
            -- detrás de algo 92% opaco el blur no se percibe, sólo cuesta GPU.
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
            ["col.border_active"]   = "rgba(ee1e1eff)",
            ["col.border_inactive"] = "rgba(221f1bff)",

            groupbar = {
                enabled             = true,
                height              = 20,
                gradients           = false,
                rounding            = 0,
                render_titles       = true,
                disable_when_only   = true,
                font_family         = "JetBrainsMono Nerd Font",
                font_size           = 11,
                font_weight_active  = 700,
                font_weight_inactive = 500,
                text_padding        = 8,
                ["col.active"]      = "rgba(ee1e1eff)",
                ["col.inactive"]    = "rgba(161311ff)",
                text_color          = "rgba(0a0908ff)",
                text_color_inactive = "rgba(eae6dfff)",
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
            bar_height    = 24,   -- handoff: title bars de 24-26px
            bar_color     = "rgba(161311ff)",
            col           = { text = "rgba(eae6dfff)" },
            bar_text_size = 12,
            bar_text_font = "JetBrainsMono Nerd Font",
            bar_buttons_alignment = "right",
            bar_blur      = false, -- coherente con blur apagado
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
            bg_col           = "rgb(0a0908)", -- bg de Valle Nevado
            workspace_method = "center current",
        },

        -- borders-plus-plus: el borde doble duro que pide el diseño.
        -- Claves numeradas confirmadas con `strings borders-plus-plus.so`:
        -- add_borders, border_size_N, col.border_N, natural_rounding.
        -- borders-plus-plus: DESACTIVADO, no por gusto. El bridge Lua no
        -- registra sus claves: `add_borders`, `border_size_1`, `col.border_1`
        -- y `natural_rounding` dan todas "unknown config key", por config y
        -- por `hyprctl eval` igual. `hyprctl keyword` tampoco sirve ("keyword
        -- can't work with non-legacy parsers"). Peor: el valor queda pegado en
        -- el estado del plugin, así que parece funcionar hasta el próximo
        -- arranque, donde el parse corre antes de que el .so cargue y vuelve
        -- al default. Misma clase de incompatibilidad que hyprswitch.
        -- Re-evaluar si el bridge Lua arregla las claves de plugin.

        -- hyprwinwrap: corre una ventana cualquiera como wallpaper vivo.
        -- Instalado desde gen3vra/hyprwinwrap (el oficial ya no lo trae) y
        -- cargado, pero SIN EFECTO hasta que exista el asset de video: no hay
        -- ninguna ventana con esta clase, así que el plugin no engancha nada y
        -- se ve el PNG estático de hyprpaper.
        --
        -- El día que aparezca el video del rider en blanco y negro:
        --   mpv --loop --no-audio --x11-name=hyprwinwrap-bg <video>
        --
        -- Claves confirmadas con `strings hyprwinwrap.so`: class, title,
        -- pos_x, pos_y, size_x, size_y. Todas planas, así que el bridge Lua
        -- las registra bien (a diferencia de las numeradas de
        -- borders-plus-plus). El default de class es "kitty-bg".
        --
        -- DESINSTALADO 2026-11-12 con el salto a Hyprland 0.57.2: upstream
        -- tiene commit_pins solo hasta 0.56.2 y no compila (incluye
        -- `desktop/view/Window.hpp`, que 0.57 movió). Su build fallido hacía
        -- abortar `hyprpm update` entero y dejaba sin cargar TODOS los
        -- plugins. Como igual no tenía efecto (falta el video), salió.
        -- Volver con `hyprpm add https://github.com/gen3vra/hyprwinwrap`
        -- cuando aparezca un pin para 0.57, y descomentar:
        -- hyprwinwrap = {
        --     class = "hyprwinwrap-bg",
        -- },

        -- hyprtrails: NO se instaló porque ya no existe. Estuvo en
        -- hyprwm/hyprland-plugins (10 commits lo mencionan, el último
        -- "move to gles3") pero lo eliminaron; hyprwm/hyprtrails da 404 y el
        -- único fork que queda (hyprtrails-wallbash) no tiene hyprpm.toml y
        -- no se toca desde febrero 2026. Un plugin de compositor sin
        -- mantenimiento ni manifest no entra.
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

    -- Botones de hyprbars: cierre en acento rojo, fullscreen en el naranja alterno.
    -- Guard: nil hasta que hyprpm carga el plugin; corre en el reload posterior.
    if hl.plugin.hyprbars then
        hl.plugin.hyprbars.add_button({
            bg_color = "rgba(ee1e1eff)",
            fg_color = "rgba(0a0908ff)",
            size = 15,
            icon = "󰅖",
            action = "hyprctl dispatch 'hl.dsp.window.close()'",
        })
        hl.plugin.hyprbars.add_button({
            bg_color = "rgba(ff5a1fff)",
            fg_color = "rgba(0a0908ff)",
            size = 15,
            icon = "",
            action = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
        })
    end
end

return M
