-- #######################################################################################
-- CAPA PERSONAL de esta máquina — plantilla de tendro-desktop.
-- hyprland.lua la carga si existe (~/.config/hypr/local.lua):
--   · apply(hl)      al leer la config: monitores, binds o reglas propias
--   · autostart(hl)  al iniciar Hyprland: programas propios
-- Si algo acá falla, hyprland.lua lo ignora y sigue (pcall): nunca te deja sin sesión.
-- Este archivo NO lo pisa install.sh al actualizar.
-- #######################################################################################
local M = {}

function M.apply(hl)
    -- Sin nada acá, cada monitor usa su modo preferido y se ubica solo (regla catch-all
    -- de hyprland.lua). Para fijar modo/posición, descomenta y ajusta. Los nombres
    -- (DP-1, HDMI-A-1, eDP-1…) salen de:  hyprctl monitors
    --
    -- hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = "auto" })
    -- hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "2560x0", scale = "auto" })
    --
    -- Binds propios (aparecen en SUPER+F1 si llevan description):
    -- hl.bind("SUPER + G", hl.dsp.exec_cmd("steam"), { description = "Abrir Steam" })
end

function M.autostart(hl)
    -- Programas propios al iniciar la sesión:
    -- hl.exec_cmd("nextcloud --background")
end

return M
