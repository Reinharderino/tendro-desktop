#pragma once
// hyprmosaic: estado global y configuración (plugin:hyprmosaic:*).

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/config/values/types/BoolValue.hpp>
#include <hyprland/src/config/values/types/IntValue.hpp>
#include <hyprland/src/config/values/types/FloatValue.hpp>
#include <hyprland/src/config/values/types/ColorValue.hpp>
#include <hyprland/src/config/values/types/StringValue.hpp>

#include "Explosion.hpp"

#include <vector>

inline HANDLE PHANDLE = nullptr;

struct SMosaicConfig {
    SP<Config::Values::CBoolValue>  enabled;   // prende/apaga el efecto
    SP<Config::Values::CIntValue>   duration;  // ms de la animación completa
    SP<Config::Values::CIntValue>   cell;      // lado de la baldosa en px lógicos
    SP<Config::Values::CFloatValue> spread;    // 0..0.9: cuánto se reparte la aparición en el tiempo
    SP<Config::Values::CFloatValue> flash;     // 0..1: intensidad del destello de cada baldosa
    SP<Config::Values::CColorValue> flashCol;  // color del destello (0xAARRGGBB)
    SP<Config::Values::CBoolValue>  debug;     // aviso en pantalla al terminar cada mosaico
    SP<Config::Values::CBoolValue>  onFocus;        // pulso de mosaico al cambiar de foco con el teclado
    SP<Config::Values::CIntValue>   focusDuration;  // ms del pulso
    SP<Config::Values::CFloatValue> focusScale;     // 0..0.9: tamaño desde el que se rearman las baldosas
    SP<Config::Values::CBoolValue>  close;          // explosión / implosión al cerrar
    SP<Config::Values::CStringValue> closeStyle;    // "explode" | "implode"
    SP<Config::Values::CIntValue>   closeDuration;  // ms
    SP<Config::Values::CIntValue>   closeDistance;  // px lógicos que viajan las baldosas (explode)
    SP<Config::Values::CIntValue>   closeCell;      // lado de la baldosa al cerrar (px lógicos)
};

struct SMosaicState {
    SMosaicConfig             config;
    std::vector<PHLWINDOWREF> running;         // ventanas con mosaico en curso (las que hay que tickear)
    std::vector<UP<SExplosion>> explosions;    // cierres en curso
};

inline UP<SMosaicState> g_pMosaic;
