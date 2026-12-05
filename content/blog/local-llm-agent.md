---
draft: false
hide_title: false

title: "Local LLM agent using llama.cpp and OpenCode"
date: 2026-04-20T11:59:08Z
updatedAt: 2026-12-05T17:55:32Z

tags:
  - "llm"
  - "linux"
---

## Overview

Hardware:

- 1x Ryzen 7 3700x
- 32 GB DDR4
- 1x NVIDIA RTX 4070 Super (12 GB)

Expected performance:

- Prompt processing @ ~1000 tk/s
- Text generation @ ~35-45 tk/s

Optimizations:

- Quantized model: UD-IQ4_XS needs about 20.5 GB resident, which fits in 12 GB of VRAM plus about 24 GB of RAM with margin;
- Quantized KV cache: allows larger context size using q8_0 for both keys and values. This halves the cache compared with f16, with negligible effect on output quality;
- Only 10 of the model's 40 layers use attention, so 131 072 tokens need only about 1.4 GB of KV cache;
- `parallel = 1` gives the whole KV cache to a single sequence instead of dividing it between concurrent requests;
- `flash-attn = on` reduces the memory and time needed for attention, and is required for a quantized V cache;
- Leverage hybrid MoE placement: `n-gpu-layers = 99` together with `cpu-moe = true` keeps attention, shared weights and the KV cache on the GPU and the routed experts in system RAM. RAM-side computation remains as only about 3B of the 35B parameters are active per token;
- With `load-mode = none`, the weights are read once into memory llama.cpp allocates itself. Mapped weights can be evicted and re-read, and they transfer to the GPU more slowly;
- Read Qwen4's n-gram embedding table (about 11.5 GB) from disk on demand (`lazy-mode = on`, `override-tensor = per_layer_token_embd=CPU`). It therefore takes no VRAM or RAM;
- Cache GPU experts: `moe-cache-mib = 4096` keeps the experts used most often in VRAM, learned at runtime. Automatic fitting is disabled (`fit = off`) so that it doesn't change the placement chosen above;
- `batch-size = 4096` and `ubatch-size = 2048` let the GPU process the RAM-side experts in large chunks, so the cost of moving them is spread over many tokens. This mainly speeds up prompt processing;
- Vision encoder is loaded but kept out of VRAM (`no-mmproj-offload = true`). This preserves the expert cache, at the cost of slower image processing.

## Notes for WSL

Increase VM RAM in `$HOME/.wslconfig`:

```ini
[wsl2]
# Leave ~6 GB for Windows
memory=26GB
swap=8GB

[experimental]
# Keep the page cache that holds the mmap'd model
autoMemoryReclaim=disabled
```

## Pre-requisites

```sh
sudo apt-get update
sudo apt-get install build-essential git libcurl4-openssl-dev curl libgomp1 cmake
```

## Llama.cpp

Download and build the inference engine:

```sh
git clone https://github.com/ggml-org/llama.cpp
cd llama.cpp

# Configure: CUDA on, Ada / sm_89 only (4070 Super), static binaries
cmake -B build \
  -DCMAKE_BUILD_TYPE=Release \
  -DGGML_CUDA=ON \
  -DCMAKE_CUDA_ARCHITECTURES=89 \
  -DBUILD_SHARED_LIBS=OFF

# Build
cmake --build build --config Release -j "$(nproc)" \
  --target llama-server llama-cli llama-mtmd-cli llama-gguf-split
```

Edit the inference server configuration file (`models.ini`):

```ini
version = 1

; llama.cpp router presets: Qwen4-35B-A3B (Unsloth UD-IQ4_XS) on an RTX 4070 Super (12 GB VRAM)
; Host: 32 GB RAM, llama.cpp in WSL2 with .wslconfig memory=26GB.
; Needs mainline llama.cpp from Dec 3 2026 or later (PR #33626, qwen4_moe support).
; Section names become the model IDs clients request ("model": "qwen4").
;
; Models download to ~/.cache/llama.cpp (WSL ext4). Never point LLAMA_CACHE at /mnt/c.
; Health check while generating: `vmstat 1` -> "bi" should stay near 0.

[*]
flash-attn = on
jinja = true
parallel = 1
ctx-size = 131072
cache-type-k = q8_0
cache-type-v = q8_0
; Only 10 of 40 layers carry KV cache: ~1.4 GB at 128K with q8_0.

; Weights are read into llama.cpp's own RAM at load time (no mmap: faster with CPU experts).
; The engram (n-gram embedding table, ~11.5 GB) still stays on disk and is read on demand.
load-mode = none
lazy-mode = on
override-tensor = per_layer_token_embd=CPU

n-gpu-layers = 99

; Big batches let the GPU chew through the RAM-side experts in large chunks (prompt processing).
batch-size = 4096
ubatch-size = 2048

; MTP: costs ~1 GB VRAM. If you try it, lower moe-cache-mib by 1024 first.
; spec-type = draft-mtp
; spec-draft-n-max = 1

; threads = 8   ; physical (P-)core count, if the default is slow


[qwen4]
; UD-IQ4_XS (~20.5 GB of weights): all experts in RAM + GPU cache of the most-used ones.
; Downloaded and cached on first start (both GGUF splits + the vision encoder).
; Offline? Start llama-server with --offline to use the cached copy.
hf-repo = unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS
load-on-startup = true

; Vision encoder, kept in system RAM (no VRAM cost; images take a few seconds longer to encode).
; To move it onto the GPU, remove no-mmproj-offload and lower moe-cache-mib by ~1024.
no-mmproj-offload = true

cpu-moe = true
fit = off
moe-cache-mib = 4096
; 5120 at 64K context; lowered to make room for the 128K KV cache. Raise while nvidia-smi
; shows headroom (the Windows desktop shares this GPU), lower on OOM.
temp = 1.0
top-p = 0.95
top-k = 20
min-p = 0.0
presence-penalty = 0.0
; Default effort is "high". Valid: xhigh, high, low, off ("medium" is rejected).
; OpenCode sets effort per agent via variants, so leave this commented.
; chat-template-kwargs = {"reasoning_effort": "low"}
```

Start llama.cpp with the configuration:

```sh
./build/bin/llama-server --models-preset models.ini --host 127.0.0.1 --port 8080
```

## OpenCode

```sh
curl -fsSL https://opencode.ai/install | bash
```

Configuration file: `~/.config/opencode/opencode.json`

```json
// ~/.config/opencode/opencode.jsonc  (OpenCode 2, native V2 config shape)
// Pairs with models.ini: llama-server router on 127.0.0.1:8080, preset [qwen4].
{
  "$schema": "https://opencode.ai/config.json",

  // Default model: provider/model-key. The root setting cannot carry a #variant.
  "model": "llamacpp/qwen4",

  "providers": {
    "llamacpp": {
      "name": "llama.cpp (4070 Super)",
      "env": [],  // no API key; add one here if you start llama-server with --api-key
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": {
        "baseURL": "http://127.0.0.1:8080/v1"
      },
      "models": {

        // Experts in RAM + GPU expert cache
        "qwen4": {
          "modelID": "qwen4",  // must match the [qwen4] section name in models.ini
          "name": "Qwen4-35B-A3B UD-IQ4_XS (expert cache)",
          "limit": {
            "context": 131072,  // keep equal to ctx-size in models.ini
            "output": 32768
          },
          "capabilities": {
            "tools": true,
            "freeform": [],        // llama.cpp only takes plain JSON-schema tools
            "input": ["text", "image"],  // vision encoder loaded via mmproj in models.ini
            "output": ["text"],
            "reasoning": { "supported": true }
          },
          // Thinking-mode sampling, sent with every request so OpenCode's own
          // defaults cannot override the llama-server preset.
          "body": {
            "temperature": 1.0,
            "top_p": 0.95,
            "top_k": 20,
            "min_p": 0.0,
            "presence_penalty": 0.0
          },
          // Pick with  llamacpp/qwen4#low  etc. No suffix = "high" (Qwen4's default).
          // Qwen4 accepts xhigh / high / low / off; "medium" is rejected.
          "variants": [
            { "id": "xhigh", "body": { "chat_template_kwargs": { "reasoning_effort": "xhigh" } } },
            { "id": "high",  "body": { "chat_template_kwargs": { "reasoning_effort": "high" } } },
            { "id": "low",   "body": { "chat_template_kwargs": { "reasoning_effort": "low" } } },
            {
              // Thinking off, with Qwen's non-thinking sampling. Same loaded model, no reload.
              "id": "off",
              "body": {
                "chat_template_kwargs": { "enable_thinking": false },
                "temperature": 0.7,
                "top_p": 0.8,
                "top_k": 20,
                "min_p": 0.0,
                "presence_penalty": 1.5
              }
            }
          ]
        }
      }
    }
  },

  "agents": {
    // All agents on the same model key, so nothing triggers a reload mid-session.
    // Main coding agent: low effort saves a lot of tokens; use #high or #xhigh for hard tasks.
    "build": { "model": "llamacpp/qwen4#low" },
    "plan":  { "model": "llamacpp/qwen4#high" },
    // Subagents share the single llama-server slot (parallel = 1), so they queue.
    "explore": { "model": "llamacpp/qwen4#low" },
    "general": { "model": "llamacpp/qwen4#low" },
    // Hidden maintenance agent (replaces V1 small_model): no thinking for titles.
    // Delete this entry if OpenCode rejects it.
    "title": { "model": "llamacpp/qwen4#off" }
  }
}
```

In a terminal, start `opencode`, use <kbd>Ctrl</kbd> + <kbd>P</kbd> to select the local model.

This OpenCode shortcut conflicts with VS Code's command palette. Open `keybindings.json` (<kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>P</kbd>, then type "shortcuts json") and add those:

```json
  {
    "key": "ctrl+p",
    "command": "workbench.action.quickOpen",
    "when": "!terminalFocus",
  },
  {
    "key": "ctrl+p",
    "command": "-workbench.action.quickOpen",
  },
```
