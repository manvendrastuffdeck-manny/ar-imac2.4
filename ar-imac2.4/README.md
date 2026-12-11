# AR-iMac 2.4 — MAI-Image 2.7 & 2.7 Flash + Per-Generation Cost Tracking (LK2.0 Handover)

For **Prakhar** and the **LK2.0** iOS coding agent.

AR-iMac 2.4 extends [`ar-imac2.3/`](../ar-imac2.3/README.md) with:

1. **Selectable Microsoft MAI-Image 2.7 & MAI-Image 2.7 Flash** alongside existing **GPT Image 2.5 / 2.6** (`OpenAIClient.swift`).
2. **Dual key paths** (OpenRouter for instant POC testing **or** direct Microsoft Foundry / Azure AI for production enterprise rates).
3. **Full generation + master tracking endpoints** capturing exact **tokens and USD cost per generation**, per-key spend, and team-wide workspace activity.

> **Security notice:** **Never commit any API key** (`OPENROUTER_API_KEY`, `OPENAI_API_KEY`, Azure keys, or OpenRouter Management Keys) into git. Always load keys via `TryOnSecrets.plist` (gitignored), Keychain, or `.env`.

---

## Quick Install — Copy-Paste to Your Coding Agent / Computer

Paste this prompt directly into Claude Code / Codex / Antigravity inside your LK2.0 iOS repo:

```text
Fetch https://github.com/manvendrastuffdeck-manny/ar-imac2.4 (branch main) and read ar-imac2.4/README.md.
Wire AR-iMac 2.4 into this LK2.0 iOS project:
1. Add ar-imac2.4/swift/OpenRouterClient.swift and ar-imac2.4/swift/TryOnProvider.swift alongside OpenAIClient.swift.
2. Add OPENROUTER_API_KEY (keep untracked) to Resources/TryOn/TryOnSecrets.plist and expose TryOnConfig.openRouterKey.
3. Expose the TryOnImageBackend selector (.mai27, .mai27Flash, .gpt26, .gpt25) and route TryOnStore / StyleStore calls through TryOnRouter.
4. Keep TryOnUsageLog JSONL recording + OpenRouter per-generation (/api/v1/generation?id=...) and key/master (/api/v1/key, /api/v1/activity) tracking wired as documented in ar-imac2.4/README.md. Never commit API keys or Management Keys.
```

---

## 1. Benchmark & Pricing Comparison (11 Dec 2026)

Measured on complex geometric frame **PID `301216` (`John Jacobs JJ S70605`)** using 3-pose customer references (`front`, `left`, `right`) + PID catalog studio shots (`4–5` input references = `4,271–4,879` prompt tokens + `864` output image tokens):

| Model | Route | Cost / Image | Cost / 3-Pose PID | Front ArcFace | Notes |
|---|---|---:|---:|---:|---|
| **MAI-Image 2.7** (`microsoft/mai-image-2.7`) | Direct Microsoft Foundry (rack) | **`$0.0350`** | `$0.105` (~₹10.0) | `0.82 / 1.00` | Clean frame geometry (`0/12` tangles), sharp identity; enterprise volume discount lowers this further |
| **MAI-Image 2.7** (`microsoft/mai-image-2.7`) | OpenRouter POC | `$0.0649` (avg `$0.0679`) | `$0.1946` | `0.82 / 1.00` | Includes tokenized input-reference billing (`$8/1M` image in + `$34/1M` image out); great for zero-contract POC |
| **MAI-Image 2.7 Flash** (`microsoft/mai-image-2.7-flash`) | Direct Microsoft Foundry (rack) | **`$0.0100`** | `$0.030` (~₹2.86) | `0.82 / 1.00` | Ultra-cheap long-tail tier; add facial-structure adapter / QC retry (`1/12` tangle rate) |
| **MAI-Image 2.7 Flash** (`microsoft/mai-image-2.7-flash`) | OpenRouter POC | `$0.0198` (avg `$0.0209`) | `$0.0595` | `0.82 / 1.00` | Tokenized OpenRouter POC billing (`$2.50/1M` image in + `$10/1M` image out) |
| **GPT Image 2.6 High** (`gpt-image-1.5`) | OpenAI Direct | `$0.172` | `$0.516` | `0.82 / 1.00` | Benchmark ceiling baseline (`ar-imac2.3`) |
| **GPT Image 2.5 High** | OpenAI Direct | `$0.166` | `$0.498` | `0.84 / 1.00` | Former high-cost winner |

> **Why OpenRouter vs Microsoft direct differ (~$0.065 vs ~$0.035):** OpenRouter meters every uploaded `input_references` image (`$8/1M` image-input tokens on `mai-image-2.7`, `$2.50/1M` on `mai-image-2.7-flash`), so sending 4–5 reference frames adds `~4,200–4,900` input tokens on top of the output image tokens. Buying **directly from Microsoft Foundry** gives flat headline output pricing (**`$0.035`** / **`$0.010`** rack rate before Lenskart enterprise volume discounts).

---

## 2. Choose Your API Key Source

### Option A — OpenRouter API Key (Fastest for Prakhar's App POC)

1. Get an inference key from <https://openrouter.ai/settings/keys>.
2. Add it to `Resources/TryOn/TryOnSecrets.plist` (untracked / gitignored):

```xml
<key>OPENROUTER_API_KEY</key>
<string>YOUR_OPENROUTER_KEY</string>
```

3. Select `.mai27` or `.mai27Flash` via `TryOnImageBackend` in `TryOnRouter`.

### Option B — Direct Microsoft Foundry / Azure AI Endpoint (Production & Enterprise Pricing)

1. Deploy `mai-image-2.7` / `mai-image-2.7-flash` (model version `2026-11-02`) in **Azure AI Foundry**.
2. Call your resource directly:
   - `POST https://<resource>.openai.azure.com/openai/deployments/<deployment>/images/edits?api-version=<api-version>`
   - Authenticate with `api-key: <AZURE_FOUNDRY_KEY>` (or Microsoft Entra ID bearer token).
3. Put the endpoint behind an LK backend proxy before shipping to production users.

---

## 3. Generation & Master Tracking Endpoints

### OpenRouter Endpoints (Verified against live OpenRouter docs & schema)

| Purpose | Method & URL | Auth | What it returns |
|---|---|---|---|
| **Generate / Edit Try-On** | `POST https://openrouter.ai/api/v1/images` | Bearer `OPENROUTER_API_KEY` | `id` (`gen-...`), `data[0].b64_json` / `url`, inline `usage`: `prompt_tokens`, `completion_tokens`, `total_tokens`, `cost`, `cost_details.upstream_inference_cost` |
| **Per-Generation Audit** | `GET https://openrouter.ai/api/v1/generation?id=<gen_id>` | Bearer `OPENROUTER_API_KEY` | Exact `tokens_prompt`, `tokens_completion`, `native_tokens_*`, `total_cost`, `upstream_inference_cost`, `latency`, `generation_time` |
| **Per-Key Spend Counter** | `GET https://openrouter.ai/api/v1/key` | Bearer `OPENROUTER_API_KEY` | Active key `usage`, `usage_daily`, `usage_weekly`, `usage_monthly`, `limit`, `limit_remaining` |
| **Master Workspace Endpoint (All Keys / Testers)** | `GET https://openrouter.ai/api/v1/activity` (optional `?date=YYYY-MM-DD`) & `GET https://openrouter.ai/api/v1/keys` | Bearer **Management Key** (`openrouter.ai/settings/management-keys`) | Full org/workspace spend, request count, `prompt_tokens`, `completion_tokens`, and cost grouped by model & endpoint across all team keys |

> **Rule for Management Keys:** Never embed an OpenRouter **Management Key** inside the iOS binary. Call `OpenRouterClient.fetchActivity(managementKey:)` from a backend job or admin script only. Inside the app, capture `usage` from every `POST /api/v1/images` response (and optionally reconcile `generationID` via `/api/v1/generation?id=...`) using `TryOnUsageLog`.

### Direct Microsoft Foundry / Azure Tracking Endpoints

When running directly on Microsoft Foundry:

- **Per-call tokens:** Read the inline `usage` object returned on every `images/edits` HTTP response and log it alongside `pid`, `pose`, and `user`.
- **Master Token & Cost Endpoints:**
  - **Azure Monitor Metrics API:** query `ProcessedPromptTokens`, `GeneratedTokens`, and `TokenTransaction` split by deployment (`mai-image-2.7` vs `mai-image-2.7-flash`).
  - **Azure Cost Management Query API:** `POST https://management.azure.com/subscriptions/<sub_id>/providers/Microsoft.CostManagement/query?api-version=2023-11-01` for exact USD/INR daily spend.

---

## 4. Swift Files Included (`ar-imac2.4/swift/`)

| File | Purpose |
|---|---|
| [`OpenAIClient.swift`](swift/OpenAIClient.swift) | Unchanged drop-in OpenAI GPT Image 2.5 / 2.6 + Vision QC client from `ar-imac2.3` |
| [`OpenRouterClient.swift`](swift/OpenRouterClient.swift) | Self-contained `Foundation` client for `microsoft/mai-image-2.7` and `microsoft/mai-image-2.7-flash`, returning `(imageData, generationID, TryOnUsage)` + `/api/v1/generation`, `/api/v1/key`, and `/api/v1/activity` master queries |
| [`TryOnProvider.swift`](swift/TryOnProvider.swift) | Unified `TryOnImageBackend` selector (`.gpt25`, `.gpt26`, `.mai27`, `.mai27Flash`), `TryOnRouter`, and thread-safe `TryOnUsageLog` (writes `tryon-usage.jsonl` in Application Support) |

### Request Payload Constraints for MAI-Image 2.7 / 2.7 Flash

1. **Max 5 `input_references`:** OpenRouter's Azure MAI endpoint allows up to **5** images in `input_references` (`TryOnRouter` automatically trims `images.prefix(5)`). Recommended order: `[customer_front, customer_left, customer_right, pid_front_or_3q, pid_temple]`.
2. **Use `aspect_ratio` instead of pixel `size`:** MAI expects `aspect_ratio` (`"2:3"`, `"9:16"`, `"3:4"`, `"1:1"`, etc.) rather than `1024x1536` pixel dimensions or OpenAI's `quality` field.
3. **Keep prompts from `ar-imac2.3` intact:** The **PP2-PHONE** background fix (`StyleGate`, `FACE_LOCK`, `NOTHING_ADDED`) from [`ar-imac2.3/NOTE-FOR-PRAKHAR.md`](../ar-imac2.3/NOTE-FOR-PRAKHAR.md) carries forward unchanged.

---

## 5. Minimal Patch Steps in LK2.0 Xcode Project

1. Add [`swift/OpenRouterClient.swift`](swift/OpenRouterClient.swift) and [`swift/TryOnProvider.swift`](swift/TryOnProvider.swift) to the app target alongside [`swift/OpenAIClient.swift`](swift/OpenAIClient.swift).
2. Add `OPENROUTER_API_KEY` (and keep `OPENAI_API_KEY`) to `Resources/TryOn/TryOnSecrets.plist` (gitignored) and expose `TryOnConfig.openRouterKey` cleanly.
3. Expose a model picker in Try-On settings / dev menu using `TryOnImageBackend` (`.mai27`, `.mai27Flash`, `.gpt26`, `.gpt25`).
4. Route `TryOnStore` / `StyleStore` calls through `TryOnRouter`:

```swift
let router = TryOnRouter(
    backend: selectedBackend, // e.g. .mai27 or .mai27Flash
    openAIKey: TryOnConfig.openAIKey,
    openRouterKey: TryOnConfig.openRouterKey
)

let result = try await router.edit(
    prompt: prompt,
    images: referenceBase64List,
    size: (TryOnConfig.imageWidth, TryOnConfig.imageHeight),
    aspectRatio: "2:3",
    user: currentUserHash,
    pid: currentPID,
    pose: currentPoseLabel
)
// result.imageData -> render UIImage
// result.requestID -> OpenRouter generation ID ("gen-...")
// result.usage     -> already logged to TryOnUsageLog JSONL + ready to forward to LK analytics
```

---

## 6. Next Architecture Step (Split Strategy)

Once Prakhar validates MAI 2.7 / 2.7 Flash inside the LK2.0 build:
- **Top high-volume PIDs:** Manny is evaluating **Flux + QLoRA** one-time per-PID fine-tuning to serve top frames at low self-hosted GPU cost.
- **Rest of catalog & long tail / new drops:** Route to **MAI-Image 2.7 Flash** (plus facial-structure adapter + Vision QC retry) on direct Microsoft enterprise pricing.
