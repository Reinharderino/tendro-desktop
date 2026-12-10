#pragma once
// Cierre de ventanas: explosión / implosión en baldosas.
// Al cerrarse una ventana (evento window.close, todavía visible) se toma una foto propia
// con makeSnapshotFB (la misma función que usa Hyprland). En cada cuadro, en la etapa
// RENDER_POST_WINDOWS, un pass element dibuja esa foto partida en baldosas que salen
// disparadas (explode) o son absorbidas al centro (implode). El desvanecido propio de
// Hyprland se apaga desde hyprland.lua (fadeOut) para que no se vean dos cosas.

#include <hyprland/src/render/pass/PassElement.hpp>
#include <hyprland/src/helpers/math/Math.hpp>

#include <chrono>
#include <vector>

namespace Render {
    class IFramebuffer;
}

struct SExplosion {
    SP<Render::IFramebuffer>              fb;          // foto (tamaño del monitor)
    PHLMONITORREF                         monitor;
    CBox                                  boxPx;       // ventana en px locales del monitor
    CBox                                  damageGlobal; // área a dañar (lógica, global)
    std::chrono::steady_clock::time_point start;
    uint32_t                              seed    = 0;
    bool                                  implode = false;
    int                                   durationMs = 420;
    double                                travelPx   = 260.0;
    double                                cellPx     = 44.0;
};

class CExplosionPassElement : public IPassElement {
  public:
    explicit CExplosionPassElement(SExplosion* ex) : m_ex(ex) {}
    virtual ~CExplosionPassElement() = default;

    virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override;
    virtual bool                          needsLiveBlur(Render::CRenderContext&) override {
        return false;
    }
    virtual bool needsPrecomputeBlur(Render::CRenderContext&) override {
        return false;
    }
    virtual std::optional<CBox> boundingBox(Render::CRenderContext& ctx) override;
    virtual const char*         passName() override {
        return "CExplosionPassElement";
    }
    virtual ePassElementType type() override {
        return EK_CUSTOM;
    }

  private:
    SExplosion* m_ex = nullptr;
};

float explosionProgress(const SExplosion& ex);
