# tendro-desktop

Escritorio **Tendro** para Arch / CachyOS: Hyprland + Quickshell con la forma **hud**
(claro, geometría angular, marcos externos tipo skin), 7 temas, atajos con ayuda en vivo
(SUPER+F1), mosaico al abrir/enfocar y explosión al cerrar ventanas (plugin
`hyprmosaic`), explorador `hyprfm` y centro de ajustes `TendroSettings`.

![Escritorio Tendro](assets/screenshots/01-escritorio.webp)

<table>
<tr>
<td><img src="assets/screenshots/02-dashboard.webp" alt="Dashboard"><br><sub>Dashboard · SUPER+N</sub></td>
<td><img src="assets/screenshots/03-bluetooth.webp" alt="Bluetooth"><br><sub>Bluetooth</sub></td>
</tr>
<tr>
<td><img src="assets/screenshots/04-mezclador.webp" alt="Mezclador"><br><sub>Mezclador de audio</sub></td>
<td><img src="assets/screenshots/05-clima.webp" alt="Clima"><br><sub>Clima</sub></td>
</tr>
<tr>
<td><img src="assets/screenshots/06-lanzador.webp" alt="Lanzador"><br><sub>Lanzador en el notch · SUPER+SPACE</sub></td>
<td><img src="assets/screenshots/07-atajos.webp" alt="Atajos"><br><sub>Todos los atajos · SUPER+F1</sub></td>
</tr>
<tr>
<td><img src="assets/screenshots/08-captura.webp" alt="Captura"><br><sub>Captura y grabación · SUPER+SHIFT+S</sub></td>
<td><img src="assets/screenshots/09-wallpapers.webp" alt="Wallpapers"><br><sub>Selector de wallpaper · SUPER+SHIFT+B</sub></td>
</tr>
<tr>
<td colspan="2"><img src="assets/screenshots/10-sesion.webp" alt="Sesión"><br><sub>Menú de sesión · SUPER+ESC</sub></td>
</tr>
</table>

<sub>Tema parkrat. Las capturas se regeneran con <code>tools/screenshots.sh</code>.</sub>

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
