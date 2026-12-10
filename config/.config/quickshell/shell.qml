// Shell de Quickshell del rice. Sólo cubre lo que se tomó como idea de Ambxst
// (dashboard, notificaciones, OSD); barra y launcher siguen en waybar/wofi.
// Código propio, no copiado de Ambxst (AGPL-3.0).
// Colores y forma: Tokens.qml (sigue al tema de theme.sh); tarjeta común: Card.qml.
import QtQuick
import Quickshell

ShellRoot {
    Osd {}
    Notifications {}
    Dashboard {}
    Bar {}
    WorkspaceOsd {}
    Lock {}
    SessionMenu {}
    WallpaperPicker {}
    CaptureMenu {}
    KeysPanel {}
    HomePanel {}
}
