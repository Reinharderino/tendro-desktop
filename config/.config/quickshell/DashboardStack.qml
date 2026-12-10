// Contenido del dashboard con páginas: la principal (DashboardContent) y las
// de detalle, que se abren desde un toggle (Hub.dashPage). La usan los dos
// hosts: el notch y el panel lateral de waybar.
import QtQuick

Item {
    id: stack
    property bool nested: false
    implicitHeight: ({ bt: bt, wifi: wifi, mixer: mixer, weather: weather })[Hub.dashPage]?.implicitHeight ?? main.implicitHeight

    DashboardContent {
        id: main
        width: stack.width
        nested: stack.nested
        spacing: stack.nested ? 12 : 20
        visible: Hub.dashPage === ""
    }
    // La página de Bluetooth busca dispositivos mientras existe: sólo se crea al abrirla.
    Loader {
        id: bt
        width: stack.width
        active: Hub.dashPage === "bt"
        visible: active
        sourceComponent: BluetoothPage { nested: stack.nested }
    }
    // Wi-Fi: escanea mientras existe, igual que Bluetooth: sólo se crea al abrirla.
    Loader {
        id: wifi
        width: stack.width
        active: Hub.dashPage === "wifi"
        visible: active
        sourceComponent: WifiPage { nested: stack.nested }
    }
    Loader {
        id: mixer
        width: stack.width
        active: Hub.dashPage === "mixer"
        visible: active
        sourceComponent: MixerPage { nested: stack.nested }
    }
    Loader {
        id: weather
        width: stack.width
        active: Hub.dashPage === "weather"
        visible: active
        sourceComponent: WeatherPage { nested: stack.nested }
    }
}
