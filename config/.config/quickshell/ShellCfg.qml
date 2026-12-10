pragma Singleton
// Lee hypr/settings/shell.json, el mismo que usan hyprland.lua y shell-mode.sh.
// `bar` es un switch aparte del modo: la barra de Quickshell se construye por
// fases y waybar sigue de barra hasta que esté a la par (shell-mode.sh bar ...).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string bar: "waybar"
    // Forma: "classic" (la de cada tema), "soft" (capa _soft) o "hud" (capa _hud de shapes.json).
    property string shape: "classic"
    // Color: "theme" (paleta del tema) o "dynamic" (settings/dynamic.json, del wallpaper).
    property string color: "theme"

    FileView {
        path: Quickshell.env("HOME") + "/.config/hypr/settings/shell.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { const c = JSON.parse(text()); root.bar = c.bar ?? "waybar"; root.shape = c.shape ?? "classic"; root.color = c.color ?? "theme"; }
            catch (e) { root.bar = "waybar"; root.shape = "classic"; root.color = "theme"; }
        }
    }
}
