#include "Explosion.hpp"
#include "globals.hpp"

#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/Framebuffer.hpp>
#include <hyprland/src/helpers/DeformableMesh.hpp>

#include <algorithm>
#include <cmath>

using namespace Render;

static float hash01(uint32_t x, uint32_t y, uint32_t seed) {
    uint32_t h = x * 374761393u + y * 668265263u + seed * 2246822519u;
    h          = (h ^ (h >> 13)) * 1274126177u;
    h ^= h >> 16;
    return (h & 0xFFFFFFu) / float(0x1000000);
}

static float easeOutCubic(float t) {
    const float u = 1.F - t;
    return 1.F - u * u * u;
}

static float easeInCubic(float t) {
    return t * t * t;
}

float explosionProgress(const SExplosion& ex) {
    const auto EL = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - ex.start).count();
    return std::clamp(sc<float>(EL) / sc<float>(std::max(1, ex.durationMs)), 0.F, 1.F);
}

std::optional<CBox> CExplosionPassElement::boundingBox(CRenderContext& ctx) {
    const auto MON = ctx.m_data.pMonitor.lock();
    if (!m_ex || !MON)
        return std::nullopt;
    return m_ex->damageGlobal.copy().translate(-MON->m_position);
}

std::vector<UP<IPassElement>> CExplosionPassElement::draw(CRenderContext& ctx) {
    if (!m_ex || !m_ex->fb || !m_ex->fb->getTexture())
        return {};
    const auto MON = m_ex->monitor.lock();
    if (!MON)
        return {};

    const auto     TEX = m_ex->fb->getTexture();
    const Vector2D TS  = TEX->m_size;
    if (TS.x <= 0 || TS.y <= 0)
        return {};

    const CBox  OUTBOX = {0, 0, MON->m_transformedSize.x, MON->m_transformedSize.y};
    const CBox& W      = m_ex->boxPx;
    if (W.empty())
        return {};

    double cell = std::max(10.0, m_ex->cellPx);
    while ((W.w / cell) * (W.h / cell) > 1600.0)
        cell *= 1.25;
    const int    COLS = std::max(1, sc<int>(std::round(W.w / cell)));
    const int    ROWS = std::max(1, sc<int>(std::round(W.h / cell)));
    const double CW = W.w / COLS, CH = W.h / ROWS;
    const double WCX = W.x + W.w / 2.0, WCY = W.y + W.h / 2.0;
    const double HALF = std::max(1.0, std::max(W.w, W.h) / 2.0);

    const float  P     = explosionProgress(*m_ex);
    const float  FLASH = std::clamp(sc<float>(g_pMosaic->config.flash->value()), 0.F, 1.F);
    const auto   FCOL  = CHyprColor(sc<uint64_t>(g_pMosaic->config.flashCol->value()));

    std::vector<SMeshRenderVertex> verts;
    verts.reserve(sc<size_t>(COLS) * ROWS * 6);
    std::vector<std::pair<CBox, float>> flashes;

    const auto push = [&](double x, double y, double u, double v) {
        verts.push_back({.x = sc<float>(x / OUTBOX.w), .y = sc<float>(y / OUTBOX.h), .u = sc<float>(u / TS.x), .v = sc<float>(v / TS.y)});
    };

    for (int ty = 0; ty < ROWS; ++ty) {
        for (int tx = 0; tx < COLS; ++tx) {
            const float R1 = hash01(tx, ty, m_ex->seed);
            const float R2 = hash01(ty + 7919, tx + 104729, m_ex->seed ^ 0x9E3779B9u);

            const double X0 = W.x + tx * CW, Y0 = W.y + ty * CH;
            const double X1 = tx == COLS - 1 ? W.x + W.w : X0 + CW;
            const double Y1 = ty == ROWS - 1 ? W.y + W.h : Y0 + CH;
            const double CX = (X0 + X1) / 2.0, CY = (Y0 + Y1) / 2.0;
            const double HW = (X1 - X0) / 2.0, HH = (Y1 - Y0) / 2.0;

            double       DX = CX - WCX, DY = CY - WCY;
            const double LEN = std::sqrt(DX * DX + DY * DY);
            if (LEN < 0.5) {
                DX = std::cos(R1 * 6.2831853);
                DY = std::sin(R1 * 6.2831853);
            } else {
                DX /= LEN;
                DY /= LEN;
            }
            // desvío de dirección: que no salgan en rayos perfectos
            const double JIT = (R2 - 0.5) * 0.7;
            const double NDX = DX * std::cos(JIT) - DY * std::sin(JIT);
            const double NDY = DX * std::sin(JIT) + DY * std::cos(JIT);
            const double NORM = std::min(1.0, LEN / HALF);

            const float DELAY = R1 * 0.22F;
            const float T     = std::clamp((P - DELAY) / (1.F - 0.22F), 0.F, 1.F);

            double offX, offY, scale, rot;
            if (!m_ex->implode) {
                const float  E    = easeOutCubic(T);
                const double DIST = m_ex->travelPx * (0.5 + 0.5 * NORM + 0.35 * R2);
                offX              = NDX * DIST * E;
                offY              = NDY * DIST * E;
                scale             = 1.0 - 0.7 * T;
                rot               = (R1 - 0.5) * 2.4 * E;
            } else {
                const float E = easeInCubic(T);
                offX          = (WCX - CX) * E * 0.97;
                offY          = (WCY - CY) * E * 0.97;
                scale         = 1.0 - T;
                rot           = (R1 - 0.5) * 3.2 * E;
            }
            if (scale <= 0.01)
                continue;

            const double NCX = CX + offX, NCY = CY + offY;
            const double CR = std::cos(rot), SR = std::sin(rot);
            const auto   corner = [&](double sx, double sy) -> std::pair<double, double> {
                const double LX = sx * HW * scale, LY = sy * HH * scale;
                return {NCX + LX * CR - LY * SR, NCY + LX * SR + LY * CR};
            };
            const auto [AX, AY] = corner(-1, -1);
            const auto [BX, BY] = corner(-1, 1);
            const auto [CX2, CY2] = corner(1, -1);
            const auto [DX2, DY2] = corner(1, 1);

            push(AX, AY, X0, Y0);
            push(BX, BY, X0, Y1);
            push(CX2, CY2, X1, Y0);
            push(CX2, CY2, X1, Y0);
            push(BX, BY, X0, Y1);
            push(DX2, DY2, X1, Y1);

            // chispa al arrancar (sólo explosión): el destello del mosaico, al revés
            if (!m_ex->implode && FLASH > 0.F && T > 0.F && T < 0.3F) {
                const double SW = HW * 2 * scale, SH = HH * 2 * scale;
                flashes.emplace_back(CBox{NCX - SW / 2, NCY - SH / 2, SW, SH}, FLASH * (1.F - T / 0.3F));
            }
        }
    }

    const float A = m_ex->implode ? 1.F - P * P * P : 1.F - P * P;
    if (!verts.empty())
        GL::g_pHyprOpenGL->renderTextureMesh(ctx, TEX, OUTBOX, verts,
                                             GL::CHyprOpenGLImpl::STextureRenderData{
                                                 .damage        = &ctx.m_data.damage,
                                                 .a             = std::clamp(A, 0.F, 1.F),
                                                 .allowCustomUV = true,
                                             });
    for (auto const& [box, a] : flashes) {
        if (box.w < 1 || box.h < 1)
            continue;
        GL::g_pHyprOpenGL->renderRect(ctx, box, CHyprColor(FCOL.r, FCOL.g, FCOL.b, FCOL.a * a), GL::CHyprOpenGLImpl::SRectRenderData{.damage = &ctx.m_data.damage});
    }
    return {};
}
