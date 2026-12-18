# AR-iMac 2.5: Meta Muse Image 2 for LK2.0 (handover)

For **Prakhar** and the **LK2.0** iOS coding agent.

AR-iMac 2.5 builds on [`ar-imac2.4/`](../ar-imac2.4/README.md). It adds one thing to the app: **Meta Muse Image 2** (and Muse Image 1) as a third image backend, next to GPT Image 2.5/2.6 and MAI-Image 2.7 / 2.7 Flash. Everything from 2.4.1 (Vision framing check, slide aspect, generation IDs, usage log) carries forward unchanged.

**Status, 18 Dec 2026: for testing in the app, not for customers.** Muse is very cheap ($0.01 a picture) and fast, but in our first runs it keeps the frame well and changes the face: skin comes out retouched and the hairline moves on side shots. MAI-Image 2.7 is still the recommended model. A full test report will follow as more runs come in.

> **Security notice:** never commit any API key (`META_MUSE_API_KEY`, `OPENROUTER_API_KEY`, `OPENAI_API_KEY`). Keep them in `TryOnSecrets.plist` (untracked), the Keychain or `.env`.

---

## Choose the model: your coding agent must ask you first

The same model makes all three Try On shots (front, left, right) and the Style pictures. Your coding agent asks you which one before it writes any code, then sets `TryOnConfig.backend`.

| | **(A) MAI-Image 2.7**, recommended | **(B) Muse Image 2**, new, for testing | (C) MAI-Image 2.7 Flash |
|---|---|---|---|
| `TryOnConfig.backend` | **`.mai27`** | `.muse2` | `.mai27Flash` |
| Key | `OPENROUTER_API_KEY` | `META_MUSE_API_KEY` | `OPENROUTER_API_KEY` |
| Cost per picture | about $0.068 | **$0.01 flat** | about $0.021 |
| Cost per 3-shot PID | about $0.20 | **$0.03** | about $0.06 |
| Time per picture | 25–35 s | **8–18 s** | 20–28 s |
| Frame (rim, temple, logo) | clean | clean in our runs | 1/12 frame errors |
| Face kept (Real-Me, see below) | **0.77** (1 run) | 0.41–0.68 (5 runs) | not scored yet |
| Main fault | none seen yet | retouched skin; hairline lifted or moved on side shots | harder under-eye lines |

Switching later is one line: change `TryOnConfig.backend` and rebuild. The cache key includes the backend, so pictures from another model are never shown.

---

## Quick install: paste to your coding agent

Paste this into Claude Code, Codex or Antigravity inside the LK2.0 iOS repo:

```text
Fetch https://github.com/manvendrastuffdeck-manny/ar-imac2.5 (branch main) and read ar-imac2.5/README.md.
Wire AR-iMac 2.5 into this LK2.0 iOS project, following section 2 of ar-imac2.5/README.md step by step.
If AR-iMac 2.4.1 (ar-imac2.4/README.md section 0) is not wired yet, do that first.
0. BEFORE writing any code, STOP and ask me which model to use for all three Try On shots (front, left, right).
   Show me the "Choose the model" table in ar-imac2.5/README.md and give me these options:
     (A) MAI-Image 2.7 — recommended: best face and frame, about $0.068 per picture (OpenRouter key)
     (B) Muse Image 2 — new, for testing: $0.01 per picture and 8-18 s, but the face comes out retouched (Meta key)
     (C) MAI-Image 2.7 Flash — about $0.021 per picture, lower quality (OpenRouter key)
   Wait for my answer. Set TryOnConfig.backend to .mai27, .muse2 or .mai27Flash. Do not pick for me.
1. Add ar-imac2.5/swift/MuseClient.swift, and replace TryOnProvider.swift with the 2.5 copy.
2. Add META_MUSE_API_KEY to Resources/TryOn/TryOnSecrets.plist (keep it untracked), add TryOnConfig.museKey,
   and pass museKey: to TryOnRouter.
3. Do not change TryOnPrompt or StylePrompt: MuseClient tags the prompt's "Image N" for Muse by itself.
4. Bump TryOnConfig.recipe so no older picture is served. Never commit API keys.
```

---

## 1. What is new in the Swift files

| File | Change in 2.5 |
|---|---|
| [`swift/MuseClient.swift`](swift/MuseClient.swift) | **New.** Meta Model API client for `muse-image-2.0` and `muse-image-1.0`: `POST https://api.meta.ai/v1/images/edits`, returns `(imageData, requestID, TryOnUsage)`. Tags images for Muse, sets the pixel size, retries once on 429/5xx. |
| [`swift/TryOnProvider.swift`](swift/TryOnProvider.swift) | Adds `case meta(model: MuseModel)`, `.muse2` / `.muse1`, a `museKey:` parameter on `TryOnRouter`, and the Muse branch in `edit`. Call sites in `TryOnStore` / `StyleStore` do not change. |
| [`swift/OpenAIClient.swift`](swift/OpenAIClient.swift), [`swift/OpenRouterClient.swift`](swift/OpenRouterClient.swift), [`swift/TryOnFraming.swift`](swift/TryOnFraming.swift) | Same as 2.4.1, copied so this folder is complete. |

All five files compile in Swift 5 and Swift 6 mode with stand-ins for the app's `TryOnConfig`, `TryOnError` and `QCReport`. **They have not been built inside the LK2.0 Xcode project.** The Muse request itself was checked live from our test bench (51 calls on 18 Dec 2026), not from the phone.

### How Muse differs from MAI (handled in `MuseClient`)

1. **Exact pixel size.** Muse Image 2 renders exactly the size asked for, so PP2 gets 1152 × 2048 and PP1 gets 1024 × 1280 / 1024 × 1536 with no aspect mapping. Allowed range: 262,144 to 4,608,000 pixels, sides in multiples of 16 (`MuseClient.size` rounds). Muse Image 1 keeps the aspect but picks its own resolution.
2. **Image tags.** Muse Image 2 names inputs `@Image1`, `@Image2` … in send order, and **every `@ImageN` mention counts toward a 10-image cap**. With all mentions tagged, the full Try On prompt with 4 images failed with HTTP 400 ("prompt gives the planner 11 images"). `MuseClient.tagImages` tags only the first mention of each `Image N` and leaves the rest as plain text, so the app's prompts work unchanged. Keep the image order from `TryOnPrompt.roles`.
3. **No retouching control.** The API has no setting for skin, beautification or edit strength. The only options are model, prompt, images, size, n, output format, `reasoning_strength` and `safety_identifier`. In our tests `reasoning_strength: low` made the face slightly worse, and five prompt variants (stricter identity lock, shorter prompt, edit-style prompt, low reasoning) all scored at or below the app's own prompt. **Prompt wording does not fix the retouching.**
4. **Billing.** $0.01 per returned image for both models; image inputs are not billed and failed calls are not billed. `TryOnUsage.costUSD` is set to 0.01 and `requestID` holds Meta's `x-request-id`.

---

## 2. Patch steps in LK2.0 (on top of 2.4.1)

**Step 1. Files.** Add `MuseClient.swift` to the app target. Replace `TryOnProvider.swift` with the 2.5 copy.

**Step 2. Key.** In `Resources/TryOn/TryOnSecrets.plist` (untracked), add `META_MUSE_API_KEY`.

**Step 3. `Features/TryOn/TryOnTypes.swift`, `TryOnConfig`:**

```swift
/// ar-imac2.5: .mai27 (recommended) · .muse2 (Meta Muse Image 2, testing) · .mai27Flash
static let backend: TryOnImageBackend = .mai27   // the model Prakhar chose

static let museKey: String = {
    guard let url = Bundle.main.url(forResource: "TryOnSecrets", withExtension: "plist"),
          let d = NSDictionary(contentsOf: url),
          let k = d["META_MUSE_API_KEY"] as? String else { return "" }
    return k.trimmingCharacters(in: .whitespacesAndNewlines)
}()

static var router: TryOnRouter {
    TryOnRouter(backend: backend, openAIKey: openAIKey, openRouterKey: openRouterKey, museKey: museKey)
}
```

- `TryOnStore.isConnected`: add `|| !TryOnConfig.museKey.isEmpty`.
- `cacheVersion` already uses `backend.cacheTag` (2.4.1), which is `meta:muse-image-2.0` for Muse.

**Step 4. Nothing else changes.** `TryOnStore` and `StyleStore` already call `TryOnConfig.router.edit(...)`. Do not pass `aspectRatio`; for Muse the router uses `size` or the slide size. The face read (`router.vision`) stays on OpenAI or OpenRouter, because Muse makes pictures only.

**Step 5. Bump the recipe** (`TryOnConfig.recipe`, for example `"ar-imac2.1.p4"` → `"ar-imac2.1.p5"`).

**Step 6. Check on the phone:** one PP2 front and one side view on `.muse2`. Look at the hairline and the skin against the customer's own scan, not only the frame. The usage log (`tryon-usage.jsonl`) should show `backend: "meta"`, `costUSD: 0.01` and a request ID.

---

## 3. Pre-filter and post-filter (our test bench)

**Pre-filter: none for Muse.** The app's prompt is sent as it is; the only change is the `@ImageN` tagging above. A Muse-specific prompt was tried (identity lock, "no retouching" wording) and scored lower in a vision-model review (GPT-6.3 Astra), so it was not adopted.

**Post-filter 1, in the app: `TryOnFraming`** (from 2.4.1). It fails a picture when the face fills the slide or the top of the head is cut off. Keep it on for Muse.

**Post-filter 2, on our test bench: the Real-Me score.** ArcFace alone was too lenient: it gave 0.67–0.72 to Muse pictures that a person rates about 0.3–0.4, because a face-recognition model is trained to ignore retouching. Real-Me compares each output with the customer's own photo at the same pose and takes the **geometric mean** of these parts, so one weak part pulls the whole score down:

| Part | What it measures | 0 → 1 |
|---|---|---|
| identity | ArcFace (w600k_r50) cosine vs the front photo | 0.40 → 0, 0.85 → 1 |
| skin | fine skin detail (pores, texture) relative to the face's own coarse shading, inside the face-skin mask (MediaPipe selfie_multiclass), face scaled to 400 px | output / photo, capped at 1; airbrushed copy ≈ 0.6 |
| hair | forehead height (brows → hairline) and hair height above the hairline, as a share of face height | exp(−(forehead change − 0.015)/0.04 − (volume change − 0.015)/0.08); changes under 0.015 are detector noise |
| shape | 8 face ratios (cheek, jaw, eyes, nose, mouth, lips, chin) from the 478 MediaPipe landmarks, front shot only | exp(−(mean ratio error − 0.02)/0.04); error under 0.02 = 1 |
| judge (optional, paid) | a vision model asked "is this an unedited photo of this person?" (`openai/gpt-6.3-astra`, about $0.02 a picture) | 4/10 → 0, 10/10 → 1 |

Calibration: the customer's own photo scores 1.0, an airbrushed copy 0.87, a different person 0.15. Without the judge the score cannot see even skin tone (studio light reads as more texture than a phone photo), so for a strict check run it with the judge. The score runs on our Mac test bench today; it is **not part of the app** and does not need to be wired in. It will come with the test report.

**Not adopted yet: best-of-N.** Muse varies about ±0.04 ArcFace from one call to the next on the same input, so making 2–3 pictures per shot ($0.02–0.03) and keeping the best Real-Me score is the most likely lever. It has not been tested enough to recommend.

---

## 4. Early results, 18 Dec 2026 (small sample)

Real-Me without the judge, average of left / front / right, one tester, our test bench's studio prompt at 1024 × 1536, a different PID in most runs:

| Model | Runs | Real-Me per run | Seen by eye |
|---|---|---|---|
| MAI-Image 2.7 | 1 | 0.77 | closest to the real face |
| Muse Image 2 | 5 | 0.41, 0.62, 0.63, 0.65, 0.68 | frame correct; skin smoothed; hairline lifted on one side shot |
| GPT Image 2.6 | 2 | 0.52, 0.61 | face drifts more than MAI |

Muse is also behind the open-source models we are testing on our own GPU on face quality (not a like-for-like test). These are early numbers, not a benchmark.

---

## 5. Spend guard

Our test bench stops every OpenRouter call once the key has spent **$30** (it reads `/api/v1/key` before each call and refuses if it cannot check). The app does not have this check: set a matching **credit limit on the OpenRouter key** in the OpenRouter dashboard, and watch Muse spend in the Meta developer console (at $0.01 a picture it is small, but the app retries on QC fails).
