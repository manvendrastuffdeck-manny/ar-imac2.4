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

## 2. Model tracker

| # | Model | Size | Licence | Status | Notes |
|---|---|---|---|---|---|
| 1 | **FLUX** (retest) | FLUX.2 [dev] 32B, FLUX.2 Klein 4B / 9B | dev: non-commercial; Klein 4B: Apache-2.0 | To test | Tested before and it was weak (Klein scored ArcFace 0.509 in Round 4). Retest with the current process: locked studio pose, multi-reference input, then **QLoRA per PID** on the highest-volume frames (the CTO split plan). |
| 2 | **MiniMax "H3"** | ~30B | To confirm | To test | Exact Hugging Face repo still to confirm. A 30B model needs fp8 or 4-bit weights to fit in 48 GB. |
| 3 | **Ideogram** | ? | To confirm | To check | Find out whether Ideogram has open weights at all. As far as we know it is API-only, and if so it moves to the API comparison. |
| — | Qwen Image Edit 2511 (baseline) | 20B | Apache-2.0 | Tested, Round 4 | Best open model so far: ArcFace **0.734** at about $0.03 on fal. The open models above have to beat this. |

Add a row here before testing any new model. Change Status to `Running`, `Done` or `Dropped` with the date.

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
- [ ] FLUX retest: 1 PID × 3 shots sample
- [ ] MiniMax H3: model repo confirmed, sample
- [ ] Ideogram: open weights found or not
