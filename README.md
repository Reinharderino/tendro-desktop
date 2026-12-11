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

## Qué te va a preguntar

Con `--yes` se responde lo de por defecto sin preguntar.

| Pregunta | Por defecto | Qué hace si dices que sí |
|---|---|---|
| ¿Instalar también las apps del dock? | No | VS Code, Chrome, Vesktop, Telegram, Thunderbird, Steam y utilidades de terminal. Si dices que no, el dock muestra los íconos igual, pero las apps no abren hasta que las instales. |
| ¿Configurar el sistema (login GDM con tema, red, bluetooth)? Pide sudo. | No | La única parte que toca el sistema fuera de tu home. Instala GDM y habilita NetworkManager y bluetooth. Responder **no** es seguro: el escritorio queda completo y el login queda como lo tienes. Se puede hacer después con `install.sh --system`. |
| No hay gestor de login activo. ¿Habilitar GDM? | Sí | Solo aparece si no tienes ninguno. Si ya usas SDDM u otro, no se cambia. |
| ¿Instalar el tema del login (GDM, capa hud)? | Sí | Pinta la pantalla de login de GDM con el estilo del escritorio. Solo se ve si usas GDM. |
| ¿Permitir que cambiar de tema actualice el login sin pedir contraseña? | Sí | Agrega una regla en `/etc/sudoers.d/tendro-gdm` que permite **solo** ese comando, validada con `visudo`. Si dices que no, al cambiar de tema el login queda con el anterior hasta que lo actualices a mano. |

## Tu capa personal

`~/.config/hypr/local.lua` es tuyo: monitores, binds y programas propios de esa máquina.
El instalador deja una plantilla comentada la primera vez y después no la pisa. Si algo
ahí falla, Hyprland lo ignora y sigue (nunca te deja sin sesión).

## Después de instalar

1. Cerrar sesión y elegir **Hyprland** en la pantalla de login (en GDM, el engranaje
   abajo a la derecha; en SDDM, el menú de sesión). Si no tienes pantalla de login,
   escribe `Hyprland` en la consola (TTY) después de entrar con tu usuario.
2. La primera vez se abre sola una terminal **"Tendro: primer arranque"**. Instala los
   plugins de Hyprland (hyprpm compila contra la versión que corre, por eso espera a
   la sesión) y aplica el tema. Puede pedir tu contraseña de sudo y tardar unos
   minutos. Si algo falla, se reintenta en el próximo inicio. A mano:
   `~/.config/hypr/scripts/tendro-firstrun.sh`.
3. SUPER+F1 muestra todos los atajos.

## Para el dueño del rice: actualizar el repo desde tu máquina

```bash
tools/sync-from-local.sh   # copia tu config viva a config/, limpia lo personal
git add -A && git commit
```

Excluye la capa personal (`local.lua`, wallpapers, monitores), lo generado
(`dynamic.json`, `hud_active.json`), respaldos y binarios, y cambia tu ruta de home por
`@HOME@` (el instalador la reemplaza por la de cada usuario).

## Preguntas frecuentes

**¿Necesito tener Hyprland instalado?**
No. La etapa base instala Hyprland, Quickshell y todo lo que el escritorio usa. Basta
con un Arch o CachyOS con usuario, red y `sudo`. Si no tienes `paru`, el instalador lo
compila desde el AUR.

**¿Sirve sobre una instalación que ya uso, con KDE, GNOME u otro Hyprland?**
Sí. Los paquetes se instalan al lado de los tuyos y no se quita nada. La config que se
reemplaza (`~/.config/hypr`, `quickshell`, `waybar`, etc.) se respalda antes en
`~/.local/state/tendro-desktop/backup-<fecha>/`. Tu escritorio anterior sigue
disponible en el login.

**¿Funciona en Ubuntu, Fedora u otra distro?**
No. Usa `pacman` y `paru`, y paquetes que solo existen en los repos de Arch y el AUR.

**Tengo NVIDIA, ¿hay que hacer algo?**
Los drivers los instalas tú, como en cualquier Arch (en CachyOS ya vienen). El
instalador detecta la tarjeta y agrega el ajuste que Quickshell necesita con NVIDIA.

**¿Y el login?**
En `--system`: si no tienes gestor de login, ofrece habilitar GDM con el tema hud. Si
usas otro (SDDM, greetd…), no lo cambia: el tema se instala pero no se usará.

**Me salió "Your config has errors: unknown config key 'plugin...'".**
Era un aviso de versiones anteriores, cuando faltaban los plugins. Actualiza
(`git pull && ./install.sh --config`) y corre `~/.config/hypr/scripts/tendro-firstrun.sh`
dentro de Hyprland.

**Un paquete falló o no existe.**
El instalador revisa cada paquete antes de instalarlo y salta los que no están en los
repos o en el AUR, con un aviso. El resto sigue. Puedes volver a correrlo cuando quieras.

**¿Cómo cambio de tema?**
`~/.config/hypr/scripts/theme.sh <tema>`, o desde TendroSettings. Temas: whiteout,
freeride, valle-nevado, kilroy, parkrat, goretex-94, sub-bass.

**¿Cómo veo los atajos?**
SUPER+F1, o el botón del teclado en la barra. Los más usados: SUPER+SPACE lanzador,
SUPER+N dashboard, SUPER+E explorador (hyprfm), SUPER+SHIFT+S captura, SUPER+SHIFT+B wallpaper, SUPER+L bloquear.

**Después de actualizar Hyprland desaparecieron los efectos de ventana.**
Los plugins se compilan para una versión exacta de Hyprland. Recompílalos con
`hyprpm update` y `~/.config/hypr/scripts/install-extras.sh hyprmosaic`, o corre de
nuevo `~/.config/hypr/scripts/tendro-firstrun.sh`. Mientras
tanto el escritorio funciona igual, solo sin esos efectos.

**¿Hay wallpapers animados?**
Sí. En TendroSettings → Wallpaper → **Descubrir** buscas videos gratis de Pexels (nieve,
montañas, neón…) y con un clic se descargan a `~/Imágenes/animados` y se aplican. La
primera vez pide una clave gratis de Pexels, que se guarda en tu llavero. También puedes
poner tus propios GIF o videos en la galería.

**¿Cómo pongo mis monitores?**
En TendroSettings → **Monitores**: arrastras los monitores para ordenarlos (al soltar se
pegan al costado más cercano) y eliges resolución, Hz, escala y rotación. Se guarda en
`~/.config/hypr/settings/monitors.json`, que es solo tuyo. Si prefieres escribirlo a
mano, usa `~/.config/hypr/local.lua`; la plantilla trae ejemplos.

**¿Cómo lo desinstalo o vuelvo atrás?**
Copia el respaldo de `~/.local/state/tendro-desktop/backup-<fecha>/` sobre tu home y
elige tu escritorio anterior en el login. Los paquetes quedan instalados; quítalos con
`paru -Rns` si quieres.

**¿Cómo actualizo?**
`cd ~/.local/share/tendro/tendro-desktop && git pull && ./install.sh --config --extras`.

## Repos relacionados

- [TendroSettings](https://github.com/Reinharderino/tendrosettings): centro de ajustes
- [hyprfm](https://github.com/Reinharderino/hyprfm): explorador de archivos
