# AR-iMac 2.4 — MAI-Image 2.7 & 2.7 Flash + Per-Generation Cost Tracking (LK2.0 Handover)

For **Prakhar** and the **LK2.0** iOS coding agent.

AR-iMac 2.4 extends [`ar-imac2.3/`](../ar-imac2.3/README.md) with:

1. **Selectable Microsoft MAI-Image 2.7 & MAI-Image 2.7 Flash** alongside existing **GPT Image 2.5 / 2.6** (`OpenAIClient.swift`).
2. **Dual key paths** (OpenRouter for instant POC testing **or** direct Microsoft Foundry / Azure AI for production enterprise rates).
3. **Full generation + master tracking endpoints** capturing exact **tokens and USD cost per generation**, per-key spend, and team-wide workspace activity.
4. **v2.4.1 (14 Dec 2026): checked against the LK2.0 V1.3 code and run live.** Fixes the face coming out too close (Apple Vision framing check + the right aspect ratio), the empty generation ID, wrong GPT model IDs, and adds the face read on the OpenRouter key. **Read [section 0](#0-v241-what-was-wrong-in-24-and-what-to-change-in-the-app) first.**
5. **Open-source model testing (started 15 Dec 2026):** FLUX 3 Image Klein, Ideogram 4.6 Dev, MiniMax H3 Image and Ming-Image 0.2 Design tested on our own NVIDIA L40S (48 GB) GPU and served through vLLM. Plan and model tracker: [`open-source-testing/`](open-source-testing/README.md).

> **Security notice:** **Never commit any API key** (`OPENROUTER_API_KEY`, `OPENAI_API_KEY`, Azure keys, or OpenRouter Management Keys) into git. Always load keys via `TryOnSecrets.plist` (gitignored), Keychain, or `.env`.

---

## Choose the model — your coding agent must ask you first

The same model makes all three Try On shots (front, left, right) and the Style pictures. **Your coding agent asks you which one before it writes any code** (step 0 of the Quick Install prompt), then sets `TryOnConfig.backend`.

| | **(A) MAI-Image 2.7** — recommended by Manny | **(B) MAI-Image 2.7 Flash** |
|---|---|---|
| `TryOnConfig.backend` | **`.mai27`** | `.mai27Flash` |
| Quality | Best: 12/12 clean frames (rim, studs, temple), sharp hardware, real skin pores | Lower: 1/12 frame tangle (PID 256691), harder under-eye / age lines |
| Front face match (ArcFace) | 0.82 | 0.82 |
| Cost per picture, OpenRouter (9:16) | about **$0.068** | about **$0.021** |
| Cost per 3-shot PID, OpenRouter | about $0.20 | about $0.06 |
| Cost per picture, Microsoft direct (rack rate) | $0.035 | $0.010 |
| Time per picture | about 25–35 s | about 20–28 s |

Measured on PID 301216 and three other PIDs (11 Dec 2026), and live on 14 Dec 2026. Switching later is one line: change `TryOnConfig.backend` and rebuild. The cache key includes the backend, so the other model's pictures are never shown.

---

## Quick Install — Copy-Paste to Your Coding Agent / Computer

Paste this prompt directly into Claude Code / Codex / Antigravity inside your LK2.0 iOS repo:

```text
Fetch https://github.com/manvendrastuffdeck-manny/ar-imac2.4 (branch main) and read ar-imac2.4/README.md.
Wire AR-iMac 2.4.1 into this LK2.0 iOS project, following section 0 of ar-imac2.4/README.md step by step.
0. BEFORE writing any code, STOP and ask me which model to use for all three Try On shots (front, left, right).
   Show me the "Choose the model" table in ar-imac2.4/README.md and give me exactly these two options:
     (A) MAI-Image 2.7 — recommended by Manny: best quality (0/12 frame errors), about $0.068 per picture on OpenRouter
     (B) MAI-Image 2.7 Flash — about 3.3x cheaper ($0.021 per picture), lower quality (1/12 frame errors, harder under-eye lines)
   Wait for my answer. Then set TryOnConfig.backend to .mai27 for (A) or .mai27Flash for (B). Do not pick for me.
1. Add ar-imac2.4/swift/OpenRouterClient.swift, TryOnProvider.swift and TryOnFraming.swift, and replace OpenAIClient.swift with the 2.4 copy.
2. Add OPENROUTER_API_KEY (keep untracked) to Resources/TryOn/TryOnSecrets.plist; add TryOnConfig.openRouterKey and TryOnConfig.backend, and put backend.cacheTag in cacheVersion.
3. Route the Try On call (TryOnStore), the Style call (StyleStore.generate) and the face read through TryOnRouter. Do not pass aspectRatio: the router takes it from the slide size.
4. In TryOnQC.check add the TryOnFraming check, and skip the white-background rule for PP2-PHONE.
5. Keep TryOnUsageLog JSONL recording. Never commit API keys or Management Keys.
```

---

## 0. v2.4.1: what was wrong in 2.4, and what to change in the app

**Checked on 14 Dec 2026** against the LK2.0 V1.3 handover code (`LK2/LK2/Features/TryOn`, `Features/Style`), and run live on OpenRouter with the app's own PP2-PHONE Try On prompt (FACE_LOCK and NOTHING_ADDED included), PID 301216, one customer, front view. The four Swift files compile in Swift 5 and Swift 6 mode (with stand-ins for the app's `TryOnConfig`, `TryOnError` and `QCReport`); **they have not been built inside the LK2.0 Xcode project**.

### 0.1 The face came out too close: cause and fix

**What happens.** MAI-Image 2.7 and 2.7 Flash always draw a tight head-and-shoulders close-up. 2.4 asked for `aspect_ratio: "2:3"`. The PP2 Try On slide is 9:16 and *fills* its frame, so a 2:3 picture loses about 16% of its width at the sides. Measured with Apple Vision (`VNDetectFaceRectanglesRequest`, the same detector as `FacePrep.faces`), the face then covers **0.75 to 0.88 of the visible width** on the eight 11 Dec MAI pictures (studio prompt), and above 0.80 the ears and the sides of the hair are cut off.

**What does not fix it** (tested live, 14 Dec):
- A framing line in the prompt ("the face fills only about a quarter of the picture's height…"): face width 0.588 without it, 0.615 and 0.641 with it.
- Sending the customer photo pre-placed on a 9:16 canvas at the right size: 0.56 to 0.60, about the same as no canvas, and 25% more input tokens.

**The fix, in two parts:**
1. **Ask for the slide's own shape.** `TryOnRouter` now picks the aspect ratio from the size it is given (`MAIAspect.closest`): PP2 1152 x 2048 → `9:16`; PP1 Try On 1024 x 1280 → `3:4` (MAI has no 4:5); PP1 Style 1024 x 1536 → `2:3`. At 9:16 the face covers **0.56 to 0.74** of the width, the same range as GPT.
2. **Check every picture with Vision** (`TryOnFraming.swift`). Face width / visible width ≥ **0.80** or less than 6% space above the face → QC failure, made once more. ≥ 0.72 → warning only. On the pictures above, every 9:16 MAI picture passes, and every 11 Dec MAI picture made at 2:3 with the studio prompt fails (4) or warns (4).

### 0.2 All gaps found

| # | Gap | Effect in the app | Fixed in |
|---|---|---|---|
| 1 | `aspect_ratio` fixed at `"2:3"` | Face too close on the 9:16 slide, ears cut (0.1) | `TryOnRouter`, `MAIAspect` |
| 2 | No QC check for a face that is too big | Bad framing shown to the customer | `TryOnFraming.swift` + step 6 below |
| 3 | `generationID` read from the JSON body | Always `""`. OpenRouter sends it only in the `x-generation-id` header (`gen-img-…`), so `/api/v1/generation?id=` could never be called | `OpenRouterClient.edit` |
| 4 | `/api/v1/generation?id=` called straight away | HTTP 404 "not found" for the first few seconds | `fetchGeneration` waits 3, 6, 12 s |
| 5 | `.gpt25` / `.gpt26` were `gpt-image-1` / `gpt-image-1.5`, and the router ignored them | Switching to GPT ran whatever `TryOnConfig.model` said | IDs now `gpt-image-2.5-sunburst` / `gpt-image-2.6-sunburst`, passed to `OpenAIClient.edit(model:)` |
| 6 | More than 5 images were trimmed silently | The temple view is the last image: trimming drops the temple lock | Now an error (the app sends at most 5) |
| 7 | Face read (Style `FaceAttributes`) needs an OpenAI or fal key | With only an OpenRouter key Style loses the face read | `TryOnRouter.vision` falls back to OpenRouter `openai/gpt-4.1-mini` (~$0.0005) |
| 8 | Cache key does not include the backend | `TryOnConfig.cacheVersion` hashes `model`: a GPT picture is served after switching to MAI, and the other way round | Step 3 below (`backend.cacheTag`) |
| 9 | `isConnected` and `TryOnError.noKey` look at the fal key | Try On says "not connected" with only an OpenRouter key | Step 3 below |
| 10 | `TryOnQC` white-background rule (2.3 note A1) | MAI PP2 pictures score 0.13 to 0.61 near-white border: **4 of 6 fail** and are paid for twice | Step 6 below |
| 11 | MAI resolution | Fixed by the model: 768 x 1365 at 9:16 (768 x 1152 at 2:3). GPT gives 1152 x 2048. Pinch-zoom past 2.5× looks soft | Not fixable through the API: cap `TryOnZoomView` zoom at 2.5× for MAI pictures |
| 12 | Calls at the same time slow each other down | One call 22 to 28 s; four at once 104 to 115 s each | Keep `StyleGate` at 2 (2.3 note A3); front view only up front |

### 0.3 Patch steps in LK2.0 (V1.3 file names)

**Step 1. Files.** Add `OpenRouterClient.swift`, `TryOnProvider.swift` and `TryOnFraming.swift` to the app target, and replace `Features/TryOn/OpenAIClient.swift` with the 2.4 copy (it adds `model:` to `edit`). If ar-imac2.3 section 5 is not applied yet, `FalClient.swift` can stay until the end.

**Step 2. Key.** `Resources/TryOn/TryOnSecrets.plist` (untracked): add `OPENROUTER_API_KEY`.

**Step 3. `Features/TryOn/TryOnTypes.swift`, `TryOnConfig` and `TryOnError`:**

```swift
/// ar-imac2.4: which model makes all three Try On shots and the Style pictures. Ask Prakhar (see "Choose the model"):
/// .mai27 = MAI-Image 2.7 (recommended, best quality) · .mai27Flash = MAI-Image 2.7 Flash (cheaper, lower quality).
static let backend: TryOnImageBackend = .mai27   // the model Prakhar chose

static let openRouterKey: String = {
    guard let url = Bundle.main.url(forResource: "TryOnSecrets", withExtension: "plist"),
          let d = NSDictionary(contentsOf: url),
          let k = d["OPENROUTER_API_KEY"] as? String else { return "" }
    return k.trimmingCharacters(in: .whitespacesAndNewlines)
}()

static var router: TryOnRouter { TryOnRouter(backend: backend, openAIKey: openAIKey, openRouterKey: openRouterKey) }
```

- In `cacheVersion`, change `let raw = "\(model)|…` to `let raw = "\(backend.cacheTag)|\(quality)|\(imageWidth)x\(imageHeight)|\(recipe)"`.
- If `openAIKey` does not exist yet (2.3 section 5 not applied), add it the same way with `OPENAI_API_KEY`, or pass `""`.
- `TryOnError.noKey`: `"Try-on isn't connected yet. Add the OpenRouter key to TryOnSecrets.plist and rebuild."`
- `TryOnStore.isConnected`: `TryOnConfig.stub || !TryOnConfig.openRouterKey.isEmpty || !TryOnConfig.openAIKey.isEmpty`.

**Step 4. `Features/TryOn/TryOnStore.swift`, the generate loop.** Replace the whole `} else { let fal = FalClient(…) … }` branch under `// 4 · Generate` (or the 2.3 `OpenAIClient` line) with:

```swift
                } else {
                    set(pid, pose, .working(stage: .generating, since: started), scan: scan)
                    let result = try await TryOnConfig.router.edit(prompt: prompt, images: images,
                                                                   user: scan.id, pid: pid, pose: pose.rawValue)
                    requestIDs.append(result.requestID)
                    png = result.imageData   // PNG from MAI; decodes like the fal / OpenAI PNG
                }
```

The fal ticket resume (`pendingFile`) goes with it: one OpenRouter request returns the picture, so there is no ticket to pick up.

Do not pass `size` or `aspectRatio`: the router uses `TryOnConfig.imageWidth x imageHeight` and picks `9:16` for PP2.

**Step 5. `Features/Style/StyleStore.swift`.** In `generate(prompt:images:stand:folder:name:)`, inside `StyleGate` (2.3 note A3):

```swift
return try await TryOnConfig.router.edit(prompt: prompt, images: images, size: StylePrompt.size).imageData
```

In the face read, replace `FalClient(key: TryOnConfig.falKey).vision(` (or `OpenAIClient(…).vision(`) with `TryOnConfig.router.vision(`. `FaceAttributes.parse` already skips the ```json fences the model adds.

**Step 6. `Features/TryOn/TryOnQC.swift`, `check(_:pose:matched:)`.** Replace the white-background lines with:

```swift
        // Only PP1 asks for a white studio; a PP2 phone photo has a grey wall and must not be retried for it.
        if !PromptPack.current.isPhone {
            if r.whiteBackground < 0.55 { r.failures.append("background is not the white studio") }
            else if r.whiteBackground < 0.8 { r.warnings.append("background is not fully white") }
        }
        // ar-imac2.4: Vision framing check (face too close / head cut off), measured as the slide shows it
        TryOnFraming.measure(cg, slide: (TryOnConfig.imageWidth, TryOnConfig.imageHeight))?.apply(to: &r)
```

**Step 7. Bump the recipe** so no picture made before this patch is served: `TryOnConfig.recipe` `"ar-imac2.1.p3"` → `"ar-imac2.1.p4"` (or `p2` → `p3` if the 2.3 note is not applied).

**Step 8. Check on the phone:** one PP2 front view and one side view on the model Prakhar chose. The whole head and both ears should be inside the slide, and the manifest should hold a `gen-img-…` request ID.

### 0.4 Live results, 14 Dec 2026 (PID 301216, PP2 app prompt, front)

| Call | Aspect | Output | Face width / visible width | Time | Cost (OpenRouter) |
|---|---|---|---:|---:|---:|
| MAI 2.7 Flash, app prompt | 2:3 | 768 x 1152 | 0.709 | 105 s* | $0.0190 |
| MAI 2.7 Flash, app prompt | 9:16 | 768 x 1365 | 0.588 | 104 s* | $0.0206 |
| MAI 2.7 Flash, + framing line | 9:16 | 768 x 1365 | 0.615 | 104 s* | $0.0207 |
| MAI 2.7, + framing line | 9:16 | 768 x 1365 | 0.641 | 115 s* | $0.0678 |
| MAI 2.7 Flash, through the 2.4.1 `TryOnRouter` (twice) | 9:16 (auto) | 768 x 1365 | 0.661, 0.735 | 28 s, 22 s | $0.0206 |

\* four calls sent at once. At 9:16 the output is 1,023 image tokens instead of 864, so OpenRouter bills about 8% more than at 2:3 (Flash $0.0206, MAI 2.7 $0.0678 per picture).

**Not tested yet:** side views, women's faces on MAI, the Style scene and look passes on MAI, and the build inside Xcode.

---

## 1. Benchmark & Pricing Comparison (11 Dec 2026)

Measured on complex geometric frame **PID `301216` (`John Jacobs JJ S70605`)** using 3-pose customer references (`front`, `left`, `right`) + PID catalog studio shots (`4–5` input references = `4,271–4,879` prompt tokens + `864` output image tokens):

| Model | Route | Cost / Image | Cost / 3-Pose PID | Front ArcFace | Notes |
|---|---|---:|---:|---:|---|
| **MAI-Image 2.7** (`microsoft/mai-image-2.7`) | Direct Microsoft Foundry (rack) | **`$0.0350`** | `$0.105` (~₹10.0) | `0.82 / 1.00` | Clean frame geometry (`0/12` tangles), sharp identity; enterprise volume discount lowers this further |
| **MAI-Image 2.7** (`microsoft/mai-image-2.7`) | OpenRouter POC | `$0.0649` (avg `$0.0679`) | `$0.1946` | `0.82 / 1.00` | Includes tokenized input-reference billing (`$8/1M` image in + `$34/1M` image out); great for zero-contract POC |
| **MAI-Image 2.7 Flash** (`microsoft/mai-image-2.7-flash`) | Direct Microsoft Foundry (rack) | **`$0.0100`** | `$0.030` (~₹2.86) | `0.82 / 1.00` | Ultra-cheap long-tail tier; add facial-structure adapter / QC retry (`1/12` tangle rate) |
| **MAI-Image 2.7 Flash** (`microsoft/mai-image-2.7-flash`) | OpenRouter POC | `$0.0198` (avg `$0.0209`) | `$0.0595` | `0.82 / 1.00` | Tokenized OpenRouter POC billing (`$2.50/1M` image in + `$10/1M` image out) |
| **GPT Image 2.6 High** (`gpt-image-2.6-sunburst`) | OpenAI Direct | `$0.172` | `$0.516` | `0.82 / 1.00` | Benchmark ceiling baseline (`ar-imac2.3`) |
| **GPT Image 2.5 High** (`gpt-image-2.5-sunburst`) | OpenAI Direct | `$0.166` | `$0.498` | `0.84 / 1.00` | Former high-cost winner |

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
| **Generate / Edit Try-On** | `POST https://openrouter.ai/api/v1/images` | Bearer `OPENROUTER_API_KEY` | Header `x-generation-id` (`gen-img-...`; the body has no `id`), `data[0].b64_json` / `url`, inline `usage`: `prompt_tokens`, `completion_tokens`, `total_tokens`, `cost`, `cost_details.upstream_inference_cost` |
| **Per-Generation Audit** | `GET https://openrouter.ai/api/v1/generation?id=<gen_id>` | Bearer `OPENROUTER_API_KEY` | 404 for the first few seconds, then exact `tokens_prompt`, `tokens_completion`, `native_tokens_*`, `total_cost`, `upstream_inference_cost`, `latency`, `generation_time` |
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
| [`OpenAIClient.swift`](swift/OpenAIClient.swift) | OpenAI GPT Image 2.5 / 2.6 + face-read client from `ar-imac2.3`; 2.4.1 adds `model:` to `edit` |
| [`OpenRouterClient.swift`](swift/OpenRouterClient.swift) | Self-contained `Foundation` client for `microsoft/mai-image-2.7` and `microsoft/mai-image-2.7-flash`, returning `(imageData, generationID, TryOnUsage)` + `/api/v1/generation`, `/api/v1/key`, and `/api/v1/activity` master queries |
| [`TryOnProvider.swift`](swift/TryOnProvider.swift) | Unified `TryOnImageBackend` selector (`.gpt25`, `.gpt26`, `.mai27`, `.mai27Flash`), `TryOnRouter` (edit + face read, aspect from slide size), and thread-safe `TryOnUsageLog` (writes `tryon-usage.jsonl` in Application Support) |
| [`TryOnFraming.swift`](swift/TryOnFraming.swift) | Apple Vision check of face size and headroom as the slide shows the picture; adds QC failures / warnings (section 0.1) |

### Request Payload Constraints for MAI-Image 2.7 / 2.7 Flash

1. **Max 5 `input_references`:** OpenRouter's Azure MAI endpoint allows up to **5** images. More is an error, never trimmed. Keep the app's own order from `TryOnPrompt.roles` (customer images first, temple last), because the prompt numbers the images in that order.
2. **Use `aspect_ratio` instead of pixel `size`:** MAI accepts only `1:1`, `4:3`, `3:4`, `16:9`, `9:16`, `3:2`, `2:3`, `auto`; no pixel size and no `quality`. Let `TryOnRouter` pick it from the slide size (section 0.1).
3. **Keep prompts from `ar-imac2.3` intact:** The **PP2-PHONE** background fix (`StyleGate`, `FACE_LOCK`, `NOTHING_ADDED`) from [`ar-imac2.3/NOTE-FOR-PRAKHAR.md`](../ar-imac2.3/NOTE-FOR-PRAKHAR.md) carries forward unchanged.

---

## 5. Minimal Patch Steps in LK2.0 Xcode Project

1. Add [`swift/OpenRouterClient.swift`](swift/OpenRouterClient.swift) and [`swift/TryOnProvider.swift`](swift/TryOnProvider.swift) to the app target alongside [`swift/OpenAIClient.swift`](swift/OpenAIClient.swift).
2. Add `OPENROUTER_API_KEY` (and keep `OPENAI_API_KEY`) to `Resources/TryOn/TryOnSecrets.plist` (gitignored) and expose `TryOnConfig.openRouterKey` cleanly.
3. Expose a model picker in Try-On settings / dev menu using `TryOnImageBackend` (`.mai27`, `.mai27Flash`, `.gpt26`, `.gpt25`).
4. Route `TryOnStore` / `StyleStore` calls through `TryOnRouter` (the exact edits are in section 0.3):

```swift
let router = TryOnRouter(
    backend: selectedBackend, // e.g. .mai27 or .mai27Flash
    openAIKey: TryOnConfig.openAIKey,
    openRouterKey: TryOnConfig.openRouterKey
)

let result = try await router.edit(
    prompt: prompt,
    images: referenceBase64List,
    size: (TryOnConfig.imageWidth, TryOnConfig.imageHeight), // aspect ratio is picked from this
    user: currentUserHash,
    pid: currentPID,
    pose: currentPoseLabel
)
// result.imageData -> render UIImage
// result.requestID -> OpenRouter generation ID ("gen-img-...", from the x-generation-id header)
// result.usage     -> already logged to TryOnUsageLog JSONL + ready to forward to LK analytics
```

---

## 6. Next Architecture Step (Split Strategy)

Once Prakhar validates MAI 2.7 / 2.7 Flash inside the LK2.0 build:
- **Top high-volume PIDs:** Manny is evaluating **Flux + QLoRA** one-time per-PID fine-tuning to serve top frames at low self-hosted GPU cost.
- **Rest of catalog & long tail / new drops:** Route to **MAI-Image 2.7 Flash** (plus facial-structure adapter + Vision QC retry) on direct Microsoft enterprise pricing.
