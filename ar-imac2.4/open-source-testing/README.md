# AR-iMac 2.4 · Open-source model testing

A sub-project of AR-iMac 2.4. It tests open-weight image models on our own GPU, so the try-on pipeline does not have to depend only on paid APIs (GPT Image, MAI-Image 2.7). The test is the same one the API models went through: put a Lenskart frame on the customer's own face, keep the face the same, and keep every detail of the frame.

Started 15 Dec 2026.

> **Never commit server addresses, usernames, passwords or API keys.** Put them in `open-source-testing/.env` (copy `env.example`). Git ignores `.env`.

---

## 1. Hardware

| | |
|---|---|
| GPU | NVIDIA **L40, 48 GB VRAM** (company GPU server, reached over SSH) |
| Serving | **vLLM** on the GPU server (OpenAI-compatible API) |
| Mac (dev) | vLLM + `vllm-metal` (Apple Silicon plugin) in `~/.venv-vllm-metal`, used to test configs and client code with small models before they go to the L40 |

What fits in 48 GB: models up to about 20B parameters in bf16, about 30–40B in fp8, and larger ones only in 4-bit. A 30B model needs fp8 or 4-bit weights.

## 2. Model tracker (updated 15 Dec 2026)

Test in this order. Every model gets a 1 PID × 3 shot sample first.

| # | Model (exact build) | Size | Fits the 48 GB L40S? | Editing / references | Licence (for Lenskart) | Status |
|---|---|---|---|---|---|---|
| 1 | **FLUX 3 Image Klein**: `black-forest-labs/flux-3-image-klein` (distilled, fast) + `flux-3-image-klein-base` (for per-PID LoRA training) | 5.6B; bf16 DiT 11.1 GB + text encoder 8.9 GB | ✅ Fits whole in bf16, with room left to train a LoRA | Edits, up to 10 reference images (face + frame shots), bounding-box edits | FLUX Kommunity licence: free only under $5M revenue, so Lenskart needs a BFL licence for production. Gated on HF. | To test |
| 2 | **Ideogram 4.6 Dev**: `ideogram-ai/Ideogram-4.6-dev` (fp8 / nf4 builds also exist) | 9.3B; bf16 DiT 18.6 GB + text encoder 16.3 GB | ✅ bf16 fits (~35 GB) | Image editing, keeps untouched detail | Non-commercial weights; business use only under $1M revenue, so production needs a sales contract. Gated on HF. Released 9 Dec 2026. | To test |
| 3 | **MiniMax H3 Image**: `MiniMaxAI/MiniMax-H3-Image`, run as `Comfy-Org/MiniMax-H3-Image` int8 | 33.1B DiT (bf16 66 GB) + 32B text encoder (67 GB). Comfy int8: DiT 21 GB (pruned) + text encoder 27 GB | ⚠️ Only int8 / GGUF builds, loaded one after the other (text encoder, then DiT). Server RAM (31 GB) is tight. | Edits one or more reference images, 6 steps, no CFG | MiniMax community licence: over $1M revenue needs written approval from MiniMax, and products must show "MiniMax-H3-Image". | To test |
| 4 | **Ming-Image 0.2 Design**: `inclusionAI/Ming-Image-0.2-Design` | 6B DiT; 53 GB of weights in total (MoE connector) | ⚠️ Validated on an 80 GB GPU, so it may not fit | Text-to-image for graphic design (UI, posters, e-commerce, text). **No photo editing.** | MIT, free for commercial use | Low priority: likely unsuitable for try-on; test once for design assets |
| — | Qwen Image Edit 2511 (baseline) | 20B | ✅ | Edits | Apache-2.0 | Done, Round 4: ArcFace **0.734**. The open models must beat this. |
| — | MAI-Image 2.7 (API reference) | — | API | Edits | Paid API | ArcFace 0.82 at $0.035–0.068 per image |

Notes:
- **Why FLUX 3 Klein is the FLUX to test:** it's the newest open FLUX (Oct 2026). Black Forest Labs reports it beats FLUX.2 Klein 9B at editing with fewer parameters. It takes face and frame reference images together, and its `-base` build is made for fine-tuning, which fits the per-PID QLoRA plan. Older FLUX.2 Klein builds are 9B (non-commercial) or 4B (Apache-2.0).
- **The L40S is an Ada GPU:** it runs FP8 and INT8 natively but **not NVFP4** (Blackwell only). Skip `nvfp4` files.
- **Gated models** (FLUX 3 Klein, Ideogram 4.6 Dev) need a Hugging Face account that has accepted each model's terms, plus a read token in `HF_TOKEN` on the server.
- **Licences:** testing for evaluation is fine. For production, only Ming (MIT) and Qwen Image Edit (Apache-2.0) are free for a company of Lenskart's size. FLUX 3, Ideogram and MiniMax each need a commercial agreement.
- **Disk:** about 160 GB for all four models in the builds above (464 GB free).
- **Runner:** ComfyUI on the L40S supports all four (Ideogram 4.6 support was added on its release day). For batch scoring, Claude calls ComfyUI workflows through its API.

## 3. How each model is tested

Run each model the same way the API models were run, so the numbers can be compared:

1. **Frames:** PID 301216 (John Jacobs JJ S70605, the hard geometric frame), plus 256691 and two more from the 2.4 benchmark.
2. **Shots:** front, left and right, on the same customer face.
3. **Measures:**
   - ArcFace face match on the front shot. To compare: MAI 2.7 scores 0.82 and GPT 2.6 High 0.82.
   - Frame tangles (out of 12).
   - Whether the skin looks real.
   - Time per image on the L40.
   - GPU cost per image (GPU hourly cost ÷ images per hour).
4. **Sample first:** run 1 PID × 3 shots and show the result before running the full set.

Results go in `open-source-testing/results/<model>/<date>/`, with a short `RESULT.md` in each folder.

## 4. vLLM setup

### On the L40 server (Linux, CUDA)

```bash
# What worked on our L40S (Ubuntu 24.04, no sudo, no gcc on the box):
~/.local/bin/uv python install 3.12
~/.local/bin/uv venv ~/vllm-env2 --python 3.12 --managed-python   # uv's Python ships Python.h
~/.local/bin/uv pip install --python ~/vllm-env2/bin/python vllm ziglang
mkdir -p ~/bin
printf '#!/bin/sh\nexec "$HOME/vllm-env2/bin/python" -m ziglang cc "$@"\n'  > ~/bin/cc
printf '#!/bin/sh\nexec "$HOME/vllm-env2/bin/python" -m ziglang c++ "$@"\n' > ~/bin/c++
chmod +x ~/bin/cc ~/bin/c++
# Triton needs a C compiler at startup, so always pass CC/CXX:
CC=$HOME/bin/cc CXX=$HOME/bin/c++ PATH=$HOME/bin:$PATH \
  ~/vllm-env2/bin/vllm serve <hf-model-id> --host 127.0.0.1 --port 8000 \
  --gpu-memory-utilization 0.90 --max-model-len 8192
```

Reach it from the laptop through an SSH tunnel. The port stays closed to the network:

```bash
ssh -N -L 8000:127.0.0.1:8000 "$GPU_USER@$GPU_HOST"
curl http://127.0.0.1:8000/v1/models
```

vLLM serves text and vision-language models (VLMs). We use those for the QC and face-read steps. Diffusion image models such as FLUX run through vLLM-Omni, diffusers or ComfyUI, depending on what each model supports. Write down which one was used in the tracker notes.

### On the Mac (Apple Silicon, for development only)

Installed 15 Dec 2026 with the official `vllm-metal` installer, which uses prebuilt vLLM + vllm-metal wheels and a Python 3.12 venv. Versions: vLLM 0.35.0, PyTorch 2.16 dev (MPS), MLX 0.32.5 (GPU). Venv size 2 GB.

```bash
source ~/.venv-vllm-metal/bin/activate
vllm --version
vllm serve Qwen/Qwen3-0.6B --port 8001   # tiny model, smoke test only
```

The Mac cannot run the 20–30B test models. Use it only to check flags and client code.

## 5. Status

- [x] Sub-project created, model list started (15 Dec 2026)
- [x] vLLM + vllm-metal installed on the Mac
- [x] GPU server login received (15 Dec). The server is an L40S with 46 GB VRAM, Ubuntu 24.04, 16 cores, 31 GB RAM and 464 GB disk. PyTorch CUDA works.
- [x] vLLM serving on the L40S (15 Dec). vLLM 0.35.0 with a user-space C compiler (zig) for Triton, no sudo needed. Safe and full-speed modes both pass, and the laptop reaches it through the SSH tunnel.
- [ ] ComfyUI on the L40S for the image models (vLLM is kept for the local LLM later)
- [x] Test list confirmed (15 Dec): FLUX 3 Image Klein, Ideogram 4.6 Dev, MiniMax H3 Image, Ming-Image 0.2 Design
- [ ] HF account: accept the FLUX 3 Klein + Ideogram 4.6 Dev terms, put the read token in `HF_TOKEN` on the server
- [ ] FLUX 3 Image Klein: 1 PID × 3 shots sample
- [ ] Ideogram 4.6 Dev: sample
- [ ] MiniMax H3 Image (int8): sample
- [ ] Ming-Image 0.2 Design: one design-asset test
