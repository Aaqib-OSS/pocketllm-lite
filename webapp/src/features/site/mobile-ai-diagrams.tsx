/**
 * Accessible, server-rendered inline SVG diagrams for the mobile AI hardware
 * article (`/blog/cpu-gpu-npu-tpu-mobile-ai`). Uses `.site` CSS tokens so
 * typography, borders, and surfaces match the editorial reading column.
 */

export function MobileSocUmaDiagram() {
  return (
    <figure className="diagram-figure">
      <div className="diagram-canvas">
        <svg
          viewBox="0 0 760 350"
          role="img"
          aria-label="Diagram comparing mobile Unified Memory Architecture where CPU, GPU, NPU/TPU, and ISP share one LPDDR5X RAM pool against discrete desktop GPU VRAM."
          width="760"
          height="350"
        >
          {/* Mobile SoC outer box */}
          <rect
            x="16"
            y="18"
            width="474"
            height="314"
            rx="16"
            fill="var(--surface)"
            stroke="var(--line-strong)"
            strokeWidth="1.5"
          />
          <text
            x="34"
            y="46"
            fill="var(--ink)"
            fontSize="14"
            fontWeight="600"
            fontFamily="var(--sans)"
          >
            Mobile SoC — Unified Memory Architecture (UMA)
          </text>
          <text
            x="34"
            y="65"
            fill="var(--muted)"
            fontSize="11.5"
            fontFamily="var(--sans)"
          >
            One physical LPDDR5 / LPDDR5X pool shared by the OS and every compute block
          </text>

          {/* Compute blocks row */}
          <rect
            x="34"
            y="86"
            width="102"
            height="86"
            rx="12"
            fill="var(--bg)"
            stroke="var(--line-strong)"
            strokeWidth="1.2"
          />
          <text x="85" y="114" textAnchor="middle" fill="var(--ink)" fontSize="13.5" fontWeight="600" fontFamily="var(--sans)">
            CPU
          </text>
          <text x="85" y="133" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            Cortex-X / Oryon
          </text>
          <text x="85" y="152" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--sans)">
            Fallback &amp; glue
          </text>

          <rect
            x="146"
            y="86"
            width="102"
            height="86"
            rx="12"
            fill="var(--bg)"
            stroke="var(--line-strong)"
            strokeWidth="1.2"
          />
          <text x="197" y="114" textAnchor="middle" fill="var(--ink)" fontSize="13.5" fontWeight="600" fontFamily="var(--sans)">
            GPU
          </text>
          <text x="197" y="133" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            Adreno / Immortalis
          </text>
          <text x="197" y="152" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--sans)">
            Vulkan / Metal
          </text>

          <rect
            x="258"
            y="86"
            width="110"
            height="86"
            rx="12"
            fill="var(--ink)"
          />
          <text x="313" y="114" textAnchor="middle" fill="#ffffff" fontSize="13.5" fontWeight="600" fontFamily="var(--sans)">
            NPU / TPU
          </text>
          <text x="313" y="133" textAnchor="middle" fill="#d4d4dc" fontSize="10.5" fontFamily="var(--mono)">
            Hexagon / Tensor
          </text>
          <text x="313" y="152" textAnchor="middle" fill="#d4d4dc" fontSize="10.5" fontFamily="var(--sans)">
            INT4/8 per watt
          </text>

          <rect
            x="378"
            y="86"
            width="94"
            height="86"
            rx="12"
            fill="var(--bg)"
            stroke="var(--line)"
            strokeWidth="1.2"
          />
          <text x="425" y="114" textAnchor="middle" fill="var(--ink)" fontSize="13" fontWeight="600" fontFamily="var(--sans)">
            ISP / Modem
          </text>
          <text x="425" y="133" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            Display &amp; OS
          </text>
          <text x="425" y="152" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--sans)">
            Also reads RAM
          </text>

          {/* Bus lines */}
          <line x1="85" y1="172" x2="85" y2="220" stroke="var(--ink)" strokeWidth="1.5" />
          <line x1="197" y1="172" x2="197" y2="220" stroke="var(--ink)" strokeWidth="1.5" />
          <line x1="313" y1="172" x2="313" y2="220" stroke="var(--ink)" strokeWidth="1.5" />
          <line x1="425" y1="172" x2="425" y2="220" stroke="var(--muted)" strokeWidth="1.2" strokeDasharray="3 3" />

          {/* Shared memory bus bar */}
          <rect x="34" y="196" width="438" height="24" rx="6" fill="var(--bg)" stroke="var(--line-strong)" />
          <text
            x="253"
            y="212"
            textAnchor="middle"
            fill="var(--ink)"
            fontSize="11"
            fontWeight="600"
            fontFamily="var(--mono)"
          >
            SHARED MEMORY BUS: ~60–100+ GB/s (LPDDR5 / LPDDR5X)
          </text>

          {/* Shared RAM pool */}
          <rect
            x="34"
            y="234"
            width="438"
            height="80"
            rx="12"
            fill="var(--bg)"
            stroke="var(--ink)"
            strokeWidth="1.4"
          />
          <text
            x="253"
            y="258"
            textAnchor="middle"
            fill="var(--ink)"
            fontSize="13.5"
            fontWeight="600"
            fontFamily="var(--sans)"
          >
            Unified System RAM (6 GB – 16 GB total)
          </text>
          <text
            x="253"
            y="279"
            textAnchor="middle"
            fill="var(--muted)"
            fontSize="11.5"
            fontFamily="var(--sans)"
          >
            Android OS (~2.5–3.5 GB) + Model Weights (Q4_K_M) + KV Cache + App UI
          </text>
          <text
            x="253"
            y="299"
            textAnchor="middle"
            fill="var(--ink-2)"
            fontSize="11"
            fontFamily="var(--mono)"
          >
            Every generated token streams all active weights across this bus
          </text>

          {/* Contrast panel: Desktop GPU */}
          <rect
            x="510"
            y="18"
            width="234"
            height="314"
            rx="16"
            fill="var(--surface)"
            stroke="var(--line)"
            strokeWidth="1.2"
          />
          <text
            x="528"
            y="46"
            fill="var(--ink)"
            fontSize="13.5"
            fontWeight="600"
            fontFamily="var(--sans)"
          >
            Desktop / Server GPU
          </text>
          <text
            x="528"
            y="65"
            fill="var(--muted)"
            fontSize="11"
            fontFamily="var(--sans)"
          >
            Separate high-speed VRAM pool
          </text>

          <rect x="528" y="88" width="198" height="58" rx="10" fill="var(--bg)" stroke="var(--line)" />
          <text x="627" y="113" textAnchor="middle" fill="var(--ink)" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            Discrete GPU / Cloud TPU
          </text>
          <text x="627" y="132" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            150–300 W active power
          </text>

          <line x1="627" y1="146" x2="627" y2="196" stroke="var(--ink)" strokeWidth="2" />
          <text x="627" y="176" textAnchor="middle" fill="var(--ink)" fontSize="11" fontWeight="600" fontFamily="var(--mono)">
            500 – 3,000+ GB/s
          </text>

          <rect x="528" y="196" width="198" height="118" rx="10" fill="var(--bg)" stroke="var(--line-strong)" />
          <text x="627" y="222" textAnchor="middle" fill="var(--ink)" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            Dedicated GDDR6 / HBM
          </text>
          <text x="627" y="244" textAnchor="middle" fill="var(--muted)" fontSize="11" fontFamily="var(--sans)">
            Not shared with OS tabs
          </text>
          <text x="627" y="264" textAnchor="middle" fill="var(--muted)" fontSize="11" fontFamily="var(--sans)">
            8x–30x wider memory bus
          </text>
          <text x="627" y="290" textAnchor="middle" fill="var(--ink-2)" fontSize="10.5" fontFamily="var(--mono)">
            Why phones need 4-bit weights
          </text>
        </svg>
      </div>
      <figcaption>
        Mobile processors share one LPDDR5/5X memory pool. Because decoding an
        LLM reads model weights on every token, shared memory bandwidth (GB/s)
        caps token speed more often than peak TOPS numbers.
      </figcaption>
    </figure>
  );
}

export function PrefillVsDecodeDiagram() {
  return (
    <figure className="diagram-figure">
      <div className="diagram-canvas">
        <svg
          viewBox="0 0 760 300"
          role="img"
          aria-label="Two-phase LLM inference pipeline showing Phase 1 Prefill (compute-bound, sets time to first token) followed by Phase 2 Decode (memory-bandwidth-bound, sets tokens per second)."
          width="760"
          height="300"
        >
          {/* Phase 1: Prefill */}
          <rect
            x="16"
            y="18"
            width="344"
            height="264"
            rx="16"
            fill="var(--surface)"
            stroke="var(--line-strong)"
            strokeWidth="1.5"
          />
          <text x="34" y="45" fill="var(--muted)" fontSize="10.5" fontWeight="600" fontFamily="var(--mono)">
            PHASE 1 · TIME TO FIRST TOKEN (TTFT)
          </text>
          <text x="34" y="69" fill="var(--ink)" fontSize="16" fontWeight="600" fontFamily="var(--sans)">
            Prefill (Prompt Processing)
          </text>

          <rect x="34" y="88" width="308" height="46" rx="10" fill="var(--bg)" stroke="var(--line)" />
          <text x="188" y="108" textAnchor="middle" fill="var(--ink)" fontSize="12" fontWeight="600" fontFamily="var(--sans)">
            All prompt + PDF RAG tokens at once
          </text>
          <text x="188" y="125" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            [t1, t2, t3, ... t2000] → parallel batch
          </text>

          <line x1="188" y1="134" x2="188" y2="152" stroke="var(--ink)" strokeWidth="1.4" />
          <polygon points="183,149 193,149 188,156" fill="var(--ink)" />

          <rect x="34" y="158" width="308" height="52" rx="10" fill="var(--ink)" />
          <text x="188" y="180" textAnchor="middle" fill="#ffffff" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            Matrix × Matrix Math (GEMM)
          </text>
          <text x="188" y="198" textAnchor="middle" fill="#d4d4dc" fontSize="10.5" fontFamily="var(--mono)">
            COMPUTE-BOUND (FLOPs / INT8 TOPS)
          </text>

          <text x="34" y="236" fill="var(--ink-2)" fontSize="11.5" fontFamily="var(--sans)">
            • Populates KV cache in RAM for the whole prompt
          </text>
          <text x="34" y="256" fill="var(--ink-2)" fontSize="11.5" fontFamily="var(--sans)">
            • GPU &amp; NPU shine here vs CPU on long prompts
          </text>

          {/* Transition arrow */}
          <line x1="360" y1="150" x2="394" y2="150" stroke="var(--ink)" strokeWidth="1.8" />
          <polygon points="391,144 401,150 391,156" fill="var(--ink)" />

          {/* Phase 2: Decode */}
          <rect
            x="402"
            y="18"
            width="342"
            height="264"
            rx="16"
            fill="var(--surface)"
            stroke="var(--line-strong)"
            strokeWidth="1.5"
          />
          <text x="420" y="45" fill="var(--muted)" fontSize="10.5" fontWeight="600" fontFamily="var(--mono)">
            PHASE 2 · STREAMING SPEED (TOK/S)
          </text>
          <text x="420" y="69" fill="var(--ink)" fontSize="16" fontWeight="600" fontFamily="var(--sans)">
            Decode (Token Generation)
          </text>

          <rect x="420" y="88" width="306" height="46" rx="10" fill="var(--bg)" stroke="var(--line)" />
          <text x="573" y="108" textAnchor="middle" fill="var(--ink)" fontSize="12" fontWeight="600" fontFamily="var(--sans)">
            1 new token per step (autoregressive loop)
          </text>
          <text x="573" y="125" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            [t_n] → reads Weights + KV cache → [t_n+1]
          </text>

          <line x1="573" y1="134" x2="573" y2="152" stroke="var(--ink)" strokeWidth="1.4" />
          <polygon points="568,149 578,149 573,156" fill="var(--ink)" />

          <rect x="420" y="158" width="306" height="52" rx="10" fill="var(--ink)" />
          <text x="573" y="180" textAnchor="middle" fill="#ffffff" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            Matrix × Vector Read (GEMV)
          </text>
          <text x="573" y="198" textAnchor="middle" fill="#d4d4dc" fontSize="10.5" fontFamily="var(--mono)">
            BANDWIDTH-BOUND (LPDDR GB/s)
          </text>

          <text x="420" y="236" fill="var(--ink-2)" fontSize="11.5" fontFamily="var(--sans)">
            • Ceiling tok/s ≈ Bus GB/s ÷ Active Weights (GB)
          </text>
          <text x="420" y="256" fill="var(--ink-2)" fontSize="11.5" fontFamily="var(--sans)">
            • Q4_K_M + Q8_0 KV cache cut bytes moved per token
          </text>
        </svg>
      </div>
      <figcaption>
        Why two phones can feel completely different: GPUs and NPUs cut wait
        time during prefill (TTFT), while LPDDR RAM bandwidth and 4-bit weight
        size govern decode speed (tokens per second).
      </figcaption>
    </figure>
  );
}

export function MobileAiSoftwareStackDiagram() {
  return (
    <figure className="diagram-figure">
      <div className="diagram-canvas">
        <svg
          viewBox="0 0 760 336"
          role="img"
          aria-label="Four-layer mobile AI execution stack from Blorple app layer to llama.cpp GGUF and LiteRT-LM runtimes, hardware backends (XNNPACK, Vulkan/OpenCL/Metal, QNN/NPU, deprecated NNAPI), and mobile silicon."
          width="760"
          height="336"
        >
          {/* Tier 1: App */}
          <rect x="16" y="14" width="728" height="58" rx="12" fill="var(--ink)" />
          <text x="34" y="38" fill="#ffffff" fontSize="13.5" fontWeight="600" fontFamily="var(--sans)">
            1. App &amp; Guard Layer (Blorple)
          </text>
          <text x="34" y="57" fill="#d4d4dc" fontSize="11" fontFamily="var(--sans)">
            RAM fit check (DeviceModelFitService) · Crash-safe context recovery · Hybrid PDF RAG · Tool calling &amp; Strict Offline
          </text>

          {/* Tier 2: Runtimes */}
          <rect x="16" y="88" width="356" height="66" rx="12" fill="var(--surface)" stroke="var(--line-strong)" strokeWidth="1.4" />
          <text x="34" y="113" fill="var(--ink)" fontSize="13.5" fontWeight="600" fontFamily="var(--sans)">
            2a. llama.cpp (.gguf)
          </text>
          <text x="34" y="133" fill="var(--muted)" fontSize="11" fontFamily="var(--mono)">
            auto / cpu / gpu · Q4_K_M · Q8_0 KV cache
          </text>

          <rect x="388" y="88" width="356" height="66" rx="12" fill="var(--surface)" stroke="var(--line-strong)" strokeWidth="1.4" />
          <text x="406" y="113" fill="var(--ink)" fontSize="13.5" fontWeight="600" fontFamily="var(--sans)">
            2b. LiteRT-LM (.litertlm)
          </text>
          <text x="406" y="133" fill="var(--muted)" fontSize="11" fontFamily="var(--mono)">
            auto / cpu / gpu / npu · Multimodal Gemma 4
          </text>

          {/* Tier 3: Hardware APIs & Delegates */}
          <rect x="16" y="170" width="218" height="72" rx="12" fill="var(--bg)" stroke="var(--line-strong)" />
          <text x="125" y="195" textAnchor="middle" fill="var(--ink)" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            CPU Kernels
          </text>
          <text x="125" y="214" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            ARM NEON / i8mm / XNNPACK
          </text>
          <text x="125" y="231" textAnchor="middle" fill="var(--muted)" fontSize="10" fontFamily="var(--sans)">
            Universal fallback on every phone
          </text>

          <rect x="248" y="170" width="224" height="72" rx="12" fill="var(--bg)" stroke="var(--line-strong)" />
          <text x="360" y="195" textAnchor="middle" fill="var(--ink)" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            GPU Compute APIs
          </text>
          <text x="360" y="214" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            Vulkan · OpenCL · Metal (iOS)
          </text>
          <text x="360" y="231" textAnchor="middle" fill="var(--muted)" fontSize="10" fontFamily="var(--sans)">
            High prefill parallelism; driver dependent
          </text>

          <rect x="486" y="170" width="258" height="72" rx="12" fill="var(--bg)" stroke="var(--line-strong)" />
          <text x="615" y="195" textAnchor="middle" fill="var(--ink)" fontSize="12.5" fontWeight="600" fontFamily="var(--sans)">
            Direct NPU / TPU Delegates
          </text>
          <text x="615" y="214" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--mono)">
            Qualcomm QNN HTP · Vendor AOT
          </text>
          <text x="615" y="231" textAnchor="middle" fill="var(--muted)" fontSize="10" fontFamily="var(--sans)">
            Replaced legacy Android NNAPI (deprecated)
          </text>

          {/* Tier 4: Silicon */}
          <rect x="16" y="258" width="218" height="62" rx="12" fill="var(--surface)" stroke="var(--line)" />
          <text x="125" y="285" textAnchor="middle" fill="var(--ink)" fontSize="13" fontWeight="600" fontFamily="var(--sans)">
            Mobile CPU
          </text>
          <text x="125" y="304" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--sans)">
            Cortex-X · Oryon · Apple A-series
          </text>

          <rect x="248" y="258" width="224" height="62" rx="12" fill="var(--surface)" stroke="var(--line)" />
          <text x="360" y="285" textAnchor="middle" fill="var(--ink)" fontSize="13" fontWeight="600" fontFamily="var(--sans)">
            Mobile GPU
          </text>
          <text x="360" y="304" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--sans)">
            Adreno · Immortalis · Apple GPU
          </text>

          <rect x="486" y="258" width="258" height="62" rx="12" fill="var(--surface)" stroke="var(--line)" />
          <text x="615" y="285" textAnchor="middle" fill="var(--ink)" fontSize="13" fontWeight="600" fontFamily="var(--sans)">
            Mobile NPU / Tensor TPU
          </text>
          <text x="615" y="304" textAnchor="middle" fill="var(--muted)" fontSize="10.5" fontFamily="var(--sans)">
            Hexagon · Tensor TPU · ANE · APU
          </text>
        </svg>
      </div>
      <figcaption>
        How an Android app dispatches model layers to silicon: Blorple pairs
        llama.cpp (<code>.gguf</code>) and LiteRT-LM (<code>.litertlm</code>)
        above modern CPU, GPU, and direct NPU/TPU delegates, with automatic CPU
        fallback when a delegate rejects a bundle.
      </figcaption>
    </figure>
  );
}
