#include "MosaicTransformer.hpp"
#include "globals.hpp"

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/animation/AnimationManager.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/pass/ClearPassElement.hpp>
#include <hyprland/src/helpers/DeformableMesh.hpp>

#include <algorithm>
#include <cmath>

using namespace Render;

// Hash entero barato y estable (por baldosa + semilla de la ventana) -> [0, 1).
static float tileHash(uint32_t x, uint32_t y, uint32_t seed) {
    uint32_t h = x * 374761393u + y * 668265263u + seed * 2246822519u;
    h          = (h ^ (h >> 13)) * 1274126177u;
    h ^= h >> 16;
    return (h & 0xFFFFFFu) / float(0x1000000);
}

static float easeOutCubic(float t) {
    const float u = 1.F - t;
    return 1.F - u * u * u;
}

CMosaicTransformer::CMosaicTransformer(PHLWINDOWREF window) : m_window(window) {
    ;
}

int CMosaicTransformer::priority() const {
    return 5;
}

bool CMosaicTransformer::active() const {
    return m_running && m_window.lock();
}

bool CMosaicTransformer::blocksDirectScanout() const {
    return active();
}

void CMosaicTransformer::start(float minScale, int durationMs) {
    m_minScale   = std::clamp(minScale, 0.F, 0.9F);
    m_durationMs = durationMs;
    // El reloj NO arranca acá: las apps tardan 100-500 ms en mandar su primer cuadro y
    // la animación se gastaba con la ventana vacía. Arranca en el primer transform() con
    // textura real (ver transform); acá sólo se arma.
    m_armedAt = std::chrono::steady_clock::now();
    m_running = true;
    m_started = false;
    m_frames  = 0;
    m_tiles   = 0;
    // semilla distinta por apertura: cada ventana arma su mosaico en otro orden
    m_seed = sc<uint32_t>(std::chrono::duration_cast<std::chrono::microseconds>(m_armedAt.time_since_epoch()).count());
    damageAndSchedule();
}

void CMosaicTransformer::stop() {
    if (!m_running)
        return;
    m_running = false;
    damageAndSchedule();

    if (g_pMosaic && g_pMosaic->config.debug->value()) {
        const std::string MSG = m_frames == 0
            ? "[hyprmosaic] arrancó pero Hyprland nunca le pidió dibujar (0 cuadros)"
            : !m_started ? "[hyprmosaic] sin primer cuadro en 3 s"
                         : "[hyprmosaic] ok: " + std::to_string(m_frames) + " cuadros, " + std::to_string(m_tiles) + " baldosas";
        HyprlandAPI::addNotification(PHANDLE, MSG, m_frames == 0 ? CHyprColor{1.0, 0.4, 0.2, 1.0} : CHyprColor{0.2, 0.8, 1.0, 1.0}, 4000);
    }
}

float CMosaicTransformer::progress() const {
    if (!m_started)
        return 0.F;
    const auto MS = std::max<Config::INTEGER>(1, m_durationMs > 0 ? m_durationMs : g_pMosaic->config.duration->value());
    const auto EL = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - m_start).count();
    return std::clamp(sc<float>(EL) / sc<float>(MS), 0.F, 1.F);
}

bool CMosaicTransformer::tick() {
    if (!m_running)
        return false;

    if (!m_window.lock()) {
        stop();
        return false;
    }
    // armado pero sin primer cuadro: se espera hasta 3 s y se abandona
    if (!m_started) {
        if (std::chrono::steady_clock::now() - m_armedAt > std::chrono::seconds(3)) {
            stop();
            return false;
        }
        damageAndSchedule();
        return true;
    }
    if (progress() >= 1.F) {
        stop();
        return false;
    }

    damageAndSchedule();
    return true;
}

void CMosaicTransformer::damageAndSchedule() const {
    const auto PWINDOW = m_window.lock();
    if (!PWINDOW)
        return;

    g_pHyprRenderer->damageWindow(PWINDOW);
    if (const auto PMONITOR = PWINDOW->m_monitor.lock())
        PMONITOR->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
    if (Animation::mgr())
        Animation::mgr()->requestTick();
}

SWindowTransformBuffer CMosaicTransformer::transform(CRenderContext& ctx, const SWindowTransformBuffer& in, const SWindowTransformContext& context) {
    if (!m_running || context.standalone || context.renderingSnapshot || !context.monitor || !in.framebuffer || !in.framebuffer->getTexture())
        return in;

    const double SCALE  = context.monitor->m_scale;
    const auto   CANVAS = pixelBoxForLogical(context.outputBox.copy().expand(1.0 / SCALE), SCALE);
    const CBox   SRC    = context.currentBox.copy().scale(SCALE);
    const auto   TEX    = in.framebuffer->getTexture()->m_size;
    if (CANVAS.empty() || SRC.empty() || TEX.x <= 0 || TEX.y <= 0)
        return in;

    // primer cuadro con contenido: recién ahora corre el reloj
    if (!m_started) {
        m_started = true;
        m_start   = std::chrono::steady_clock::now();
    }

    const auto OUT = g_pHyprRenderer->getWorkBuffer(ctx, CANVAS.size());
    if (!OUT)
        return {.framebuffer = in.framebuffer, .box = in.box, .success = false};

    // Grilla: baldosas de `cell` px lógicos; tope ~2500 baldosas (ventanas enormes -> baldosas más grandes).
    double cellPx = std::max<double>(8.0, sc<double>(g_pMosaic->config.cell->value())) * SCALE;
    while ((SRC.w / cellPx) * (SRC.h / cellPx) > 2500.0)
        cellPx *= 1.25;
    const int    COLS = std::max(1, sc<int>(std::round(SRC.w / cellPx)));
    const int    ROWS = std::max(1, sc<int>(std::round(SRC.h / cellPx)));
    const double CW   = SRC.w / COLS;
    m_tiles           = COLS * ROWS;
    m_frames++;
    const double CH   = SRC.h / ROWS;

    const float  P      = progress();
    const float  SPREAD = std::clamp(sc<float>(g_pMosaic->config.spread->value()), 0.F, 0.9F);
    const float  FLASH  = std::clamp(sc<float>(g_pMosaic->config.flash->value()), 0.F, 1.F);
    const auto   FCOL   = CHyprColor(sc<uint64_t>(g_pMosaic->config.flashCol->value()));

    std::vector<SMeshRenderVertex> verts;
    verts.reserve(sc<size_t>(COLS) * ROWS * 6);
    struct SFlash {
        CBox  box;
        float a;
    };
    std::vector<SFlash> flashes;

    const auto vtx = [&](double px, double py, double rx, double ry) -> SMeshRenderVertex {
        // posición (escalada) normalizada a SRC; textura desde el punto en reposo
        return {
            .x = sc<float>((px - SRC.x) / SRC.w),
            .y = sc<float>((py - SRC.y) / SRC.h),
            .u = sc<float>((rx - in.box.x) / TEX.x),
            .v = sc<float>((ry - in.box.y) / TEX.y),
        };
    };

    for (int ty = 0; ty < ROWS; ++ty) {
        for (int tx = 0; tx < COLS; ++tx) {
            const float DELAY = tileHash(tx, ty, m_seed) * SPREAD;
            const float T     = std::clamp((P - DELAY) / std::max(0.0001F, 1.F - SPREAD), 0.F, 1.F);
            // apertura: la baldosa no existe hasta su turno; pulso: espera a escala mínima
            if (T <= 0.F && m_minScale <= 0.F)
                continue;

            const float  S  = m_minScale + (1.F - m_minScale) * easeOutCubic(T);
            const double X0 = SRC.x + tx * CW, Y0 = SRC.y + ty * CH;
            const double X1 = tx == COLS - 1 ? SRC.x + SRC.w : X0 + CW;
            const double Y1 = ty == ROWS - 1 ? SRC.y + SRC.h : Y0 + CH;
            const double MX = (X0 + X1) / 2.0, MY = (Y0 + Y1) / 2.0;
            const double HX = (X1 - X0) / 2.0 * S, HY = (Y1 - Y0) / 2.0 * S;
            const double A0 = MX - HX, B0 = MY - HY, A1 = MX + HX, B1 = MY + HY;

            verts.emplace_back(vtx(A0, B0, X0, Y0));
            verts.emplace_back(vtx(A0, B1, X0, Y1));
            verts.emplace_back(vtx(A1, B0, X1, Y0));
            verts.emplace_back(vtx(A1, B0, X1, Y0));
            verts.emplace_back(vtx(A0, B1, X0, Y1));
            verts.emplace_back(vtx(A1, B1, X1, Y1));

            if (FLASH > 0.F && T < 1.F)
                flashes.push_back({CBox{A0, B0, A1 - A0, B1 - B0}.translate(-CANVAS.pos()), FLASH * (1.F - T)});
        }
    }

    GL::CFramebufferBindingGuard bindings{g_pHyprRenderer->glBackend()};
    auto                         state      = ctx.saveDrawState();
    auto&                        renderData = ctx.m_data;
    g_pHyprRenderer->bindFB(ctx, OUT);
    renderData.damage = CRegion{0, 0, sc<int>(CANVAS.w), sc<int>(CANVAS.h)};
    renderData.fbSize = CANVAS.size();
    g_pHyprRenderer->setProjectionType(ctx, RPT_EXPORT);

    g_pHyprRenderer->draw(ctx, CClearPassElement::SClearData{CHyprColor(0, 0, 0, 0)});
    if (!verts.empty())
        GL::g_pHyprOpenGL->renderTextureMesh(ctx, in.framebuffer->getTexture(), SRC.copy().translate(-CANVAS.pos()), verts,
                                             GL::CHyprOpenGLImpl::STextureRenderData{
                                                 .damage        = &renderData.damage,
                                                 .a             = 1.F,
                                                 .allowCustomUV = true,
                                             });

    for (auto const& f : flashes) {
        if (f.box.w < 1 || f.box.h < 1)
            continue;
        GL::g_pHyprOpenGL->renderRect(ctx, f.box, CHyprColor(FCOL.r, FCOL.g, FCOL.b, FCOL.a * f.a),
                                      GL::CHyprOpenGLImpl::SRectRenderData{.damage = &renderData.damage});
    }

    return {.framebuffer = OUT, .box = CANVAS};
}
