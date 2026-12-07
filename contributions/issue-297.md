---
layout: default
title: "Issue #297 — MTP draft KV window: image (mtmd) chunk past ~51k context fails with \"failed to find a memory slot\" → HTTP 500 — marvinjohanning.de"
description: "Summary With MTP speculative decoding and the default LLAMASPECDRAFTWINDOW (auto), sending an image once the prompt is deeper than the draft window (~…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#297](https://github.com/stew675/llama-cpp-rdna-boosts/issues/297) — MTP draft KV window: image (mtmd) chunk past ~51k context fails with "failed to find a memory slot" → HTTP 500

**closed** 2026-11-10 · landed as [fcd2b31d2a](https://github.com/stew675/llama-cpp-rdna-boosts/commit/fcd2b31d2ac02278f3bf1494213ffb35a7503e80) (2026-11-10) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/297)


## The report

## Summary

With MTP speculative decoding and the default `LLAMA_SPEC_DRAFT_WINDOW` (auto), sending an image once the
prompt is deeper than the draft window (~51k tokens at `-c 204800`) fails the whole request:

```
I decoding image batch 1/1, n_tokens_batch = 1014
W decode: failed to find a memory slot for batch of size 1014
E spec      process: llama_process(ctx_dft) head=0 failed rc=1 (pos=56549)
E post-decode callback failed
E slot   operator(): id  0 | task 4 | failed to decode mtmd chunk, idx = 56549, res = 1
E slot   operator(): id  0 | task 4 | failed to process mtmd chunk, res = -1
E srv    send_error: task id = 4, error: failed to process mtmd chunk
```

The same image works fine in a short prompt (`idx = 194`). It also failed live at `pos=83186` during a long agent session.

## Environment

**Build**
- `v16-a691b2345-r245` (llama.cpp commit `9e0d39dd8`, build 12221), and reproduced on `r235` (`69d36099b`, build 11903).
  The draft window has been on by default since r178.

**Hardware / OS**
- GPU 0: AMD Radeon RX 7900 GRE (gfx1100, 16 GB). GPU 1: AMD Radeon RX 9070 (gfx1201, 16 GB)
- Ryzen 7 5700X3D, 64 GB RAM, ROCm 7.2.4, Linux 7.3.1 (CachyOS)

**Model**
- Swift-Qwen3.8-27B, Q4_K_M (16.78 GiB, 5.27 BPW). Arch `qwen35`, built-in MTP head (`nextn_predict_layers = 1`)
- mmproj: Qwen3.8-27B vision projector, Q8_0

**Server settings (router preset)**
- `device = ROCm1,ROCm0`, `split-mode = tensor`, `n-gpu-layers = 99`
- `ctx-size = 204800`, `ubatch-size = 1024`, `cache-type-k/v = q8_0`, 1 slot
- `spec-type = draft-mtp-adaptive,ngram-mod`, `spec-draft-n-max = 7`, `spec-draft-n-start = 7`
- `image-max-tokens = 1024`, `slot-prompt-similarity = 0.5`, `cache-ram = 16000`
- Env: `GGML_CUDA_MMB_RDNA3=0 GGML_CUDA_ALLREDUCE=ce GGML_CUDA_MIN_FREE_MIB=128 GGML_CUDA_DISABLE_GRAPHS=1 ROCBLAS_USE_HIPBLASLT=1 GGML_CUDA_FA_STAGE_PREALLOC=2`

Startup log:
```
create_memory: MTP draft KV window = 51200 cells per sequence (draft cache 51712 of 204800 cells per stream, n_seq_max 1, per-sequence streams; LLAMA_SPEC_DRAFT_WINDOW -- the target still verifies every token)
common_draft_reserve_estimate: ... kv 119 (...) ... (n_ctx 204800, kv cells 52224, MTP draft window, ...)
```

## Repro

1. Start llama-server with an M-RoPE vision model, MTP enabled, and the default draft window.
2. Send one chat request: ~57k tokens of text, then an image (~1000 image tokens) at the end.
3. → HTTP 500 `failed to process mtmd chunk`. The same request with a short text prefix succeeds.

## Analysis

The tests below show the window is the cause (turning it off fixes the failure). The mechanism is my reading
of the code. I haven't instrumented cell positions to confirm it:

- The windowed draft cache is `win + n_ubatch` cells (here 51200 + 512).
- `llama_kv_cache::find_slot` frees space by reusing cells whose **position** is more than `n_swa` behind
  `seq_pos_max + 1` (`llama-kv-cache.cpp`, the SWA branch).
- That works for text, where every token advances the position by 1. With M-RoPE, an image's ~1014 tokens
  share (nearly) one temporal position. Once the window is full, the 512 spare cells run out partway through
  the image, `seq_pos_max` barely moves, no further cells become reclaimable, and `prepare()` fails.
- More generally, a window of W *positions* holds more than W *cells* whenever images sit inside it, so
  "window + one batch" is not enough spare room for multimodal prompts.
- Secondary: the draft cache was sized with a 512-cell batch (51712), while the reserve estimate assumed
  `ubatch-size` 1024 (52224). The two sizing paths disagree about `n_ubatch` for the draft context.

## Suggested fix

1. In the windowed MTP draft cache, when freeing by position doesn't give enough cells, evict the
   sequence's oldest cells (a true ring). The window is already an approximation the target verifies,
   so this costs a little acceptance, never correctness.
2. Safety net: a failed draft decode (`llama_process(ctx_dft)` rc=1) should drop or disable drafting for
   that chunk instead of failing the request. A draft-only failure shouldn't be able to return a 500.
3. Make the draft context's `n_ubatch` match the reserve estimate.

## Test results (same deep request: 57,571-token prompt, image at idx 56,549)

| Build | `LLAMA_SPEC_DRAFT_WINDOW` | Draft cache | Result |
|---|---|---|---|
| r245 (`9e0d39dd8`) | unset (auto) | 51,712 cells | **HTTP 500**, `failed to find a memory slot for batch of size 1014` |
| r235 (`69d36099b`) | unset (auto) | 51,712 cells | **HTTP 500**, same error, so not a new regression |
| r245 (`9e0d39dd8`) | `0` | 204,800 cells (425 MiB) | **HTTP 200** |

## Workaround (tested)

`LLAMA_SPEC_DRAFT_WINDOW=0`: full draft cache, 425 MiB instead of 107 MiB at q8_0 / 204800 ctx (+318 MiB).

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">DA</span> <b>@DanoPTT</b> <span class="orion-quiet">· 2026-11-10</span></p>

Another data point for the window: in #293 we see a decode slowdown on dense Qwen3.8-27B (draft-mtp, `-np 2 --kv-unified -c 262144`, Windows) that starts exactly when the drafter's ring wraps. It's −12 to −13 % past 65,536 tokens on r236+ (moving to ~32k at `-c 131072`) and grows with the size of the draft cache. `LLAMA_SPEC_DRAFT_WINDOW=0` removes it completely, the same workaround as here. Our production also runs with `--mmproj`, so we've switched to `WINDOW=0` for both reasons.

Question for @stew675: could both issues come from the same place, i.e. how the windowed draft cache reuses cells by position after the wrap? Here it fails outright when the position stops advancing; in #293 every draft step afterwards seems to work over more of the cache than the window.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-10</span></p>

Thanks for this report, it was precise enough to reproduce directly, and your analysis was right on all three
counts. Fixed in **r248** (`v16-a691b2345-r248`, tag and fork branch `rdna-boosts` are both current).

## Reproduced

Your log signature came back verbatim on a stock Qwen3.8-27B + its own projector (`-c 8192`,
`--spec-draft-kv-window 2048`, a ~1500 token text prompt then a 1024 token image), and again at your own
geometry (`-c 131072` with `auto` granting 65536 cells, a 69k token prompt, a 1024 token image):

```
I decoding image batch 1/1, n_tokens_batch = 1024
W decode: failed to find a memory slot for batch of size 1024
E spec      process: llama_process(ctx_dft) head=0 failed rc=1 (pos=6717)
E post-decode callback failed
```

So yes, your reading of the mechanism is exactly right: `find_slot` reclaims a cell by its **position**
(`n_swa` test), that is a complete ring for text, and an M-RoPE image puts every row on one temporal
position (`mtmd_image_tokens_get_decoder_pos()` gives them all `pos.t = pos_0`), so `seq_pos_max` does not
move while the batch eats cells, nothing new becomes reclaimable, and the `win + n_ubatch` spare room runs
out mid-chunk. A window of W positions really does hold more than W cells whenever images sit inside it.

## What r248 changes

1. **The windowed draft cache is a true ring now** (your suggestion 1). `find_slot` gets a second pass that
   only a truncating window cache takes: when position-based reclaim cannot place the batch, it evicts the
   sequence's oldest cells, exactly as many as the batch needs. Only cells strictly *below* every position
   the batch writes are eligible, so the overwrite purge can never reach a freshly written cell, which also
   makes it safe on a re-decode. A model's own sliding-window attention never takes this path (there a cell
   inside the window is still attended). It logs one INFO line the first time it happens. It is inert for
   text: a 42k token run past an 8192-cell window reports zero evictions, so nothing changes on the path
   the r247 measurement covered.
2. **A draft-only failure can no longer fail a request** (your suggestion 2). A failed draft decode drops the
   draft KV and retries once (a batch is always placeable in an empty cache); if it still fails, that
   sequence just stops drafting until the next request. The target decodes the tokens itself. I verified
   this separately by disabling the ring: the same request then answers 200 with byte-identical text instead
   of 500.
3. **The `n_ubatch` disagreement is gone** (your suggestion 3). `common_draft_reserve_derive()` read the
   target's `-ub` while the draft context caps its own with `MTP_DRAFT_N_UBATCH` (512), so the reserve and
   `--fit` charged `PAD(win + 1024)` for a `PAD(win + 512)` cache: your `kv cells 52224` against
   `draft cache 51712`. Both now go through one function, so the two lines agree.

## Verification

Your exact request shape now answers 200 with the ring firing on the image sub-batch, and the text is
byte-identical to the same request with `--spec-draft-kv-window 0`. `scripts/gate-spec-draft-window.sh` grew
multimodal arms (`mtmd_win` / `mtmd_win0`) that fail unless the image batch is wider than the spare room, the
ring was actually needed, and neither arm logs `failed to find a memory slot`; it also asserts that the
reserve estimate and the allocated cache report the same cell count. Defaults are unchanged: the draft window
is still `0` by default (r247), and no new environment variable was added.

## On your #293 question

Partly. Both issues live in the same position-keyed window, and this one is a direct consequence of it. But
the #293 slowdown past the wrap is not this failure: there the text stays correct and the measured cost is a
lower draft acceptance (0.500 to 0.453) plus a per-step cost past the wrap that grows with the window. The
ring does not change that cost, so a windowed run is still a deliberate opt-in: if you are running
`LLAMA_SPEC_DRAFT_WINDOW=0` (now `--spec-draft-kv-window 0`, the default) for the decode reason, keep doing
that. If you ever do want the window for VRAM, it will now survive your image at the end of a long prompt.

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

