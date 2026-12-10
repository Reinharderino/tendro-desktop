// hyprmosaic: las ventanas aparecen armándose en mosaico (baldosas que brotan en orden
// aleatorio con un destello de color). Plugin para Hyprland 0.57 (API de transformadores).
#define WLR_USE_UNSTABLE

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowEffectsController.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/render/transformer/TransformerList.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>

#include <algorithm>

#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/animation/AnimationManager.hpp>
#include <hyprland/src/ipc/s1/S1.hpp>

#include "globals.hpp"
#include "MosaicTransformer.hpp"

static SP<IPC::Socket1::SCommand> g_testCmd;

// No cambiar esta función.
APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

static CMosaicTransformer* mosaicOf(PHLWINDOW w) {
    return w ? w->effects().transformers()->get<CMosaicTransformer>() : nullptr;
}

// Anota la ventana para tickearla (una sola vez aunque se relance el mosaico).
static void track(PHLWINDOW w) {
    auto& run = g_pMosaic->running;
    if (std::ranges::none_of(run, [&](const PHLWINDOWREF& r) { return r.lock() == w; }))
        run.emplace_back(w->m_self);
}

static void onWindowOpen(PHLWINDOW w) {
    if (!w || !g_pMosaic->config.enabled->value())
        return;
    // pantalla completa (juegos, video): sin efecto
    if (Fullscreen::controller()->isFullscreen(w))
        return;

    auto* M = mosaicOf(w);
    if (!M)
        M = w->effects().transformers()->emplace<CMosaicTransformer>(w->m_self);
    if (!M)
        return;

    M->start();
    track(w);
}

// Pulso al cambiar de foco: SÓLO por teclado (atajos, dispatch de foco, cambio de
// ventana). Nada de foco-sigue-al-mouse ni clics: se dispararía con cada pasada del cursor.
static void onWindowFocus(PHLWINDOW w, Desktop::eFocusReason reason) {
    if (!w || !g_pMosaic->config.enabled->value() || !g_pMosaic->config.onFocus->value())
        return;
    constexpr uint32_t KEYBOARD = Desktop::FOCUS_REASON_KEYBIND | Desktop::FOCUS_REASON_DISPATCH_FOCUSWINDOW |
        Desktop::FOCUS_REASON_SWITCH_TO_WINDOW_SOFT | Desktop::FOCUS_REASON_SWITCH_TO_WINDOW_HARD;
    if (!(sc<uint32_t>(reason) & KEYBOARD))
        return;
    if (Fullscreen::controller()->isFullscreen(w))
        return;

    auto* M = mosaicOf(w);
    if (!M)
        M = w->effects().transformers()->emplace<CMosaicTransformer>(w->m_self);
    if (!M)
        return;

    M->start(sc<float>(g_pMosaic->config.focusScale->value()), sc<int>(g_pMosaic->config.focusDuration->value()));
    track(w);
}

// Cierre: foto propia mientras la ventana sigue visible (el evento window.close llega
// antes de que Hyprland la desmapee) y explosión dibujada por CExplosionPassElement.
static void onWindowClose(PHLWINDOW w) {
    if (!w || !g_pMosaic->config.enabled->value() || !g_pMosaic->config.close->value())
        return;
    if (Fullscreen::controller()->isFullscreen(w))
        return;
    const auto MON = w->m_monitor.lock();
    if (!MON)
        return;

    auto FB = g_pHyprRenderer->makeSnapshotFB(w);
    if (!FB)
        return;   // ventana no visible (otro workspace) o renderer ocupado: sin efecto

    const CBox   GLOBAL = w->getFullWindowBoundingBox();
    const double TRAVEL = std::max<Config::INTEGER>(0, g_pMosaic->config.closeDistance->value());

    auto ex          = makeUnique<SExplosion>();
    ex->fb           = FB;
    ex->monitor      = MON;
    ex->boxPx        = GLOBAL.copy().translate(-MON->m_position).scale(MON->m_scale);
    ex->damageGlobal = GLOBAL.copy().expand(TRAVEL + 2.0 * std::max<Config::INTEGER>(8, g_pMosaic->config.closeCell->value()));
    ex->start        = std::chrono::steady_clock::now();
    ex->seed         = sc<uint32_t>(std::chrono::duration_cast<std::chrono::microseconds>(ex->start.time_since_epoch()).count());
    ex->implode      = g_pMosaic->config.closeStyle->value() == "implode";
    ex->durationMs   = sc<int>(std::max<Config::INTEGER>(1, g_pMosaic->config.closeDuration->value()));
    ex->travelPx     = TRAVEL * MON->m_scale;
    ex->cellPx       = std::max<Config::INTEGER>(8, g_pMosaic->config.closeCell->value()) * MON->m_scale;

    g_pHyprRenderer->damageBox(ex->damageGlobal);
    MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
    if (Animation::mgr())
        Animation::mgr()->requestTick();
    g_pMosaic->explosions.emplace_back(std::move(ex));
}

// Etapa de render: con el contexto vivo, cada cierre en curso de ESTE monitor agrega su
// pass element (encima de las ventanas, debajo de las capas top/overlay).
static void onRenderStage(const Event::SRenderStageEvent& e) {
    if (e.stage != RENDER_POST_WINDOWS || !e.context || !e.monitor || g_pMosaic->explosions.empty())
        return;
    for (auto const& ex : g_pMosaic->explosions) {
        if (ex->monitor.lock() == e.monitor)
            Render::IHyprRenderer::addPassElement(e.context->get(), makeUnique<CExplosionPassElement>(ex.get()));
    }
}

static void tickExplosions() {
    auto& exs = g_pMosaic->explosions;
    if (exs.empty())
        return;
    std::erase_if(exs, [](const UP<SExplosion>& ex) {
        const auto MON  = ex->monitor.lock();
        const bool DONE = !MON || explosionProgress(*ex) >= 1.F;
        g_pHyprRenderer->damageBox(ex->damageGlobal);   // también el último: borra los restos
        if (!DONE && MON)
            MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
        return DONE;
    });
    if (!exs.empty() && Animation::mgr())
        Animation::mgr()->requestTick();
}

// Un tick por cuadro de animación: avanza los mosaicos en curso y limpia los terminados.
static void onTick() {
    tickExplosions();
    auto& run = g_pMosaic->running;
    if (run.empty())
        return;

    std::erase_if(run, [](const PHLWINDOWREF& ref) {
        const auto W = ref.lock();
        if (!W)
            return true;
        auto* M = mosaicOf(W);
        if (M && M->tick())
            return false;
        // terminó: sale de la lista de la ventana (vuelve al render directo)
        W->effects().transformers()->removeInactive();
        return true;
    });
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    const std::string HASH        = __hyprland_api_get_hash();
    const std::string CLIENT_HASH = __hyprland_api_get_client_hash();
    if (HASH != CLIENT_HASH) {
        HyprlandAPI::addNotification(PHANDLE, "[hyprmosaic] No cargado: compilado para otra versión de Hyprland. Recompilá con make.",
                                     CHyprColor{1.0, 0.2, 0.2, 1.0}, 6000);
        throw std::runtime_error("[hyprmosaic] version mismatch");
    }

    g_pMosaic = makeUnique<SMosaicState>();
    auto& c   = g_pMosaic->config;
    c.enabled  = makeShared<Config::Values::CBoolValue>("plugin:hyprmosaic:enabled", "Mosaico al abrir ventanas", true);
    c.duration = makeShared<Config::Values::CIntValue>("plugin:hyprmosaic:duration", "Duración del mosaico (ms)", 480);
    c.cell     = makeShared<Config::Values::CIntValue>("plugin:hyprmosaic:cell", "Lado de la baldosa (px lógicos)", 36);
    c.spread   = makeShared<Config::Values::CFloatValue>("plugin:hyprmosaic:spread", "Reparto de la aparición en el tiempo (0-0.9)", 0.55F);
    c.flash    = makeShared<Config::Values::CFloatValue>("plugin:hyprmosaic:flash", "Intensidad del destello por baldosa (0-1)", 0.85F);
    c.flashCol = makeShared<Config::Values::CColorValue>("plugin:hyprmosaic:col.flash", "Color del destello", 0xFFD97706);

    HyprlandAPI::addConfigValueV2(PHANDLE, c.enabled);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.duration);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.cell);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.spread);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.flash);
    c.debug    = makeShared<Config::Values::CBoolValue>("plugin:hyprmosaic:debug", "Aviso en pantalla al terminar cada mosaico", false);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.flashCol);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.debug);
    c.onFocus       = makeShared<Config::Values::CBoolValue>("plugin:hyprmosaic:on_focus", "Pulso de mosaico al cambiar de foco con el teclado", true);
    c.focusDuration = makeShared<Config::Values::CIntValue>("plugin:hyprmosaic:focus_duration", "Duración del pulso de foco (ms)", 260);
    c.focusScale    = makeShared<Config::Values::CFloatValue>("plugin:hyprmosaic:focus_scale", "Escala desde la que se rearman las baldosas (0-0.9)", 0.4F);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.onFocus);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.focusDuration);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.focusScale);
    c.closeStyle    = makeShared<Config::Values::CStringValue>("plugin:hyprmosaic:close_style", "Cierre: explode | implode", "explode");
    c.close         = makeShared<Config::Values::CBoolValue>("plugin:hyprmosaic:close", "Explosión/implosión al cerrar ventanas", true);
    c.closeDuration = makeShared<Config::Values::CIntValue>("plugin:hyprmosaic:close_duration", "Duración del cierre (ms)", 420);
    c.closeDistance = makeShared<Config::Values::CIntValue>("plugin:hyprmosaic:close_distance", "Distancia que viajan las baldosas (px)", 260);
    c.closeCell     = makeShared<Config::Values::CIntValue>("plugin:hyprmosaic:close_cell", "Lado de la baldosa al cerrar (px)", 44);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.close);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.closeStyle);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.closeDuration);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.closeDistance);
    HyprlandAPI::addConfigValueV2(PHANDLE, c.closeCell);

    // `hyprctl hyprmosaic`: lanza el mosaico sobre la ventana activa (prueba a demanda).
    g_testCmd = HyprlandAPI::registerHyprCtlCommand(PHANDLE, IPC::Socket1::SCommand{
        .name    = "hyprmosaic",
        .match   = IPC::Socket1::COMMAND_MATCH_PREFIX,
        .handler = [](const IPC::Socket1::SRequest&) -> IPC::Socket1::SResponse {
            const auto W = Desktop::focusState()->window();
            if (!W)
                return IPC::Socket1::SResponse{"hyprmosaic: no hay ventana activa"};
            auto* M = mosaicOf(W);
            if (!M)
                M = W->effects().transformers()->emplace<CMosaicTransformer>(W->m_self);
            if (!M)
                return IPC::Socket1::SResponse{"hyprmosaic: no se pudo crear el transformador"};
            M->start();
            track(W);
            return IPC::Socket1::SResponse{"hyprmosaic: mosaico lanzado sobre la ventana activa"};
        },
    });

    static auto POPEN = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { onWindowOpen(w); });
    static auto PTICK = Event::bus()->m_events.tick.listen([] { onTick(); });
    static auto PFOCUS = Event::bus()->m_events.window.active.listen([](PHLWINDOW w, Desktop::eFocusReason r) { onWindowFocus(w, r); });
    static auto PCLOSE = Event::bus()->m_events.window.close.listen([](PHLWINDOW w) { onWindowClose(w); });
    static auto PSTAGE = Event::bus()->m_events.render.stage.listen([](const Event::SRenderStageEvent& e) { onRenderStage(e); });

    HyprlandAPI::reloadConfig();

    return {"hyprmosaic", "Las ventanas aparecen armándose en mosaico.", "Tendro", "0.1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    // CRÍTICO: ningún transformador nuestro puede sobrevivir a la descarga del .so
    // (su vtable vive acá). Se detienen todos y se sacan de cada ventana.
    for (auto const& w : Desktop::windowState()->windows()) {
        if (!w)
            continue;
        if (auto* M = mosaicOf(w)) {
            M->stop();
            w->effects().transformers()->removeInactive();
        }
    }
    if (g_pMosaic) {
        g_pMosaic->running.clear();
        // los pass elements de un cuadro no sobreviven al cuadro: limpiar es seguro acá
        for (auto const& ex : g_pMosaic->explosions)
            g_pHyprRenderer->damageBox(ex->damageGlobal);
        g_pMosaic->explosions.clear();
    }
    if (g_testCmd)
        HyprlandAPI::unregisterHyprCtlCommand(PHANDLE, g_testCmd);
}
