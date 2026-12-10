#pragma once
// Transformador de ventana (API oficial IWindowTransformer de Hyprland 0.57):
// al abrir una ventana la dibuja como una malla de baldosas sueltas que brotan en
// orden pseudoaleatorio desde tamaño cero, cada una con un destello de color que se
// apaga mientras crece. Mismo camino que el wobble de Hyprland (renderTextureMesh).

#include <hyprland/src/render/transformer/Transformer.hpp>

#include <chrono>

class CMosaicTransformer : public Render::IWindowTransformer {
  public:
    explicit CMosaicTransformer(PHLWINDOWREF window);
    virtual ~CMosaicTransformer() = default;

    virtual Render::SWindowTransformBuffer transform(Render::CRenderContext& ctx, const Render::SWindowTransformBuffer& in,
                                                     const Render::SWindowTransformContext& context);
    virtual int                            priority() const;
    virtual bool                           active() const;
    virtual bool                           blocksDirectScanout() const;

    // minScale 0 = apertura (brotan desde la nada); > 0 = pulso de foco (se rearman sin
    // ocultar el contenido). durationMs <= 0 = la duración de la config.
    void                                   start(float minScale = 0.F, int durationMs = 0);
    void                                   stop();
    // avanza un cuadro: daña la ventana y pide otro; false cuando terminó
    bool                                   tick();

  private:
    float                                  progress() const;
    void                                   damageAndSchedule() const;

    PHLWINDOWREF                           m_window;
    std::chrono::steady_clock::time_point  m_start;     // primer cuadro real (arranca el reloj)
    std::chrono::steady_clock::time_point  m_armedAt;   // evento de apertura
    bool                                   m_running = false;
    bool                                   m_started = false;
    int                                    m_frames  = 0;   // diagnóstico: cuadros dibujados
    float                                  m_minScale   = 0.F;
    int                                    m_durationMs = 0;
    int                                    m_tiles   = 0;   // diagnóstico: baldosas de la grilla
    uint32_t                               m_seed    = 0;
};
