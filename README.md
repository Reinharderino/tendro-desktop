# tendro-desktop

Escritorio **Tendro** para Arch / CachyOS: Hyprland + Quickshell con la forma **hud**
(claro, geometría angular, marcos externos tipo skin), 7 temas, atajos con ayuda en vivo
(SUPER+F1), mosaico al abrir/enfocar y explosión al cerrar ventanas (plugin
`hyprmosaic`), explorador `hyprfm` y centro de ajustes `TendroSettings`.

![wallpaper por defecto](assets/wallpapers/tendro-grid.png)

## Instalar (en un Arch / CachyOS recién instalado)

```bash
git clone https://github.com/Reinharderino/tendro-desktop.git ~/.local/share/tendro/tendro-desktop
~/.local/share/tendro/tendro-desktop/install.sh
```

Sin opciones instala **base + config + extras** y pregunta por las apps y el sistema.
Ver qué haría sin cambiar nada: `install.sh --dry-run`.

| Etapa | Qué hace |
|---|---|
| `--base` | Hyprland, Quickshell, portales, utilidades, fuentes, herramientas de compilación |
| `--config` | Respalda tu config en `~/.local/state/tendro-desktop/` y copia la del repo |
| `--extras` | TendroSettings, hyprfm, hyprmosaic, plugins de hyprpm, fuentes cyber, tema inicial |
| `--apps` | Apps del dock: VS Code, Chrome, Vesktop, Telegram, Thunderbird, Steam… |
| `--system` | (sudo) GDM con tema hud, NetworkManager, bluetooth, regla sudoers del login |

Opciones: `--theme <nombre>` (whiteout por defecto; también freeride, valle-nevado,
kilroy, parkrat, goretex-94, sub-bass), `--yes`, `--dry-run`.

Se puede volver a correr para **actualizar**: respalda antes, copia encima y nunca toca
tu capa personal.

## Tu capa personal

`~/.config/hypr/local.lua` es tuyo: monitores, binds y programas propios de esa máquina.
El instalador deja una plantilla comentada la primera vez y después no la pisa. Si algo
ahí falla, Hyprland lo ignora y sigue (nunca te deja sin sesión).

## Después de instalar

1. Cerrar sesión y entrar a **Hyprland**.
2. Si no estaba corriendo durante la instalación: `~/.config/hypr/scripts/theme.sh whiteout`
   y `hyprpm update` (los plugins de hyprpm necesitan la sesión).
3. SUPER+F1 muestra todos los atajos.

## Para el dueño del rice: actualizar el repo desde tu máquina

```bash
tools/sync-from-local.sh   # copia tu config viva a config/, limpia lo personal
git add -A && git commit
```

Excluye la capa personal (`local.lua`, wallpapers, monitores), lo generado
(`dynamic.json`, `hud_active.json`), respaldos y binarios, y cambia tu ruta de home por
`@HOME@` (el instalador la reemplaza por la de cada usuario).

## Repos relacionados

- [TendroSettings](https://github.com/Reinharderino/tendrosettings): centro de ajustes
- [hyprfm](https://github.com/Reinharderino/hyprfm): explorador de archivos
