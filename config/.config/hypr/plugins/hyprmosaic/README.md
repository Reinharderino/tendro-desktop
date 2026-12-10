# hyprmosaic

Plugin para Hyprland 0.57: las ventanas aparecen armándose en mosaico. Baldosas que
brotan en orden aleatorio desde tamaño cero, cada una con un destello del color de acento
que se apaga mientras crece.

Usa la API oficial de transformadores de ventana (`IWindowTransformer`), el mismo camino
que el efecto gelatinoso (wobble) de Hyprland. No parchea funciones internas.

## Compilar

```
cd ~/.config/hypr/plugins/hyprmosaic
make
```

Se compila contra el Hyprland instalado (`pkg-config hyprland`). Después de cada
actualización de Hyprland hay que volver a correr `make`. Si no coincide la versión, el
plugin se niega a cargar y muestra un aviso: no rompe nada.

## Probar (sin dejarlo fijo)

```
hyprctl plugin load ~/.config/hypr/plugins/hyprmosaic/hyprmosaic.so
```

Abre cualquier ventana. Para quitarlo:

```
hyprctl plugin unload ~/.config/hypr/plugins/hyprmosaic/hyprmosaic.so
```

Si algo saliera muy mal y Hyprland se cerrara, al volver a entrar el plugin NO está
cargado: no se carga solo hasta que lo agregues al arranque.

## Opciones (`plugin:hyprmosaic:*`)

| opción      | por defecto  | qué hace                                            |
|-------------|--------------|-----------------------------------------------------|
| `enabled`   | `true`       | prende o apaga el efecto                            |
| `duration`  | `360`        | duración total en ms                                |
| `cell`      | `36`         | lado de la baldosa en px lógicos                    |
| `spread`    | `0.55`       | 0 = todas a la vez, 0.9 = muy escalonado            |
| `flash`     | `0.6`        | intensidad del destello de cada baldosa (0 = sin)   |
| `col.flash` | `0xFFD97706` | color del destello                                  |

En el modo `hud`, `hyprland.lua` lo configura solo, con el acento de la paleta activa.

## Límites

- Sólo la **apertura**. El cierre de ventanas Hyprland lo dibuja como una foto fuera del
  sistema de transformadores; hacerlo en mosaico requiere otro enfoque (fase 2).
- Sin efecto en ventanas que abren en pantalla completa (juegos, video).
