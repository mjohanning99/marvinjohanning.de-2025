---
layout: default
title: "Issue #381 — Prefill on a mixed RDNA3 + RDNA4 tensor split: ggml-org/llama.cpp#31746 for RDNA3 plus no GQA padding on RDNA4 (+4.7 % at 32k, +7.2 % at 82k) — marvinjohanning.de"
description: "Hi stew! I was once again doing some experimenting and I stumbled across an open PR for RDNA 3 in upstream llama.cpp which hasn't been merged there ye…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#381](https://github.com/stew675/llama-cpp-rdna-boosts/issues/381) — Prefill on a mixed RDNA3 + RDNA4 tensor split: ggml-org/llama.cpp#31746 for RDNA3 plus no GQA padding on RDNA4 (+4.7 % at 32k, +7.2 % at 82k)

**closed** 2026-11-27 · landed as [a220c09d0e](https://github.com/stew675/llama-cpp-rdna-boosts/commit/a220c09d0eddb47c7943a0e12c6c251b66338318) (2026-11-28) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/381)


## The report

Hi stew!

I was once again doing some experimenting and I stumbled across an open PR for RDNA 3 in upstream llama.cpp which
hasn't been merged there yet (ggml-org/llama.cpp#31746). Taking that PR and also applying a small padding fix to the
RDNA 4 prefill attention had a solid positive effect on prefill on my mixed 7900 GRE + 9070 tensor split, at no cost
in quality. On my mixed pair, each alone in tensor split did not meaningfully affect prefill speeds, because the one
faster card still had to wait for the one slower card. Hence both fixes here. Note that this mostly helps at deeper
context depths, as that is where attention typically gets heavier. At lower depths, there was a measurable but only
very slight increase in prefill speeds; most of the improvements were seen at deeper depths. Below is my agent's
write-up; happy to run more tests!

---

Written by an LLM for @mjohanning99

## Setup

- RX 9070 (gfx1201) + RX 7900 GRE (gfx1100), `-sm tensor`, 50:50, ROCm 10.1 runtime, rdna-boosts r368.
- Swift 1.5 (Qwen3.8-27B fine-tune, arch `qwen35`: 16 full-attention layers, head dim 256, GQA 24/4, i.e. 12 Q / 2 KV
  heads and a group of 6 per card), own Q5 quant (55 % Q6_K, 40 % Q5_K), `-fa on -ctk q8_0 -ctv q8_0 -ub 1024 -b 4096`,
  `GGML_CUDA_ALLREDUCE=q8ce`.

## Why the pair doesn't get faster from either fix alone

A `rocprofv3 --kernel-trace` of one 39,045-token prefill (24 November, r353, 701 attention calls per card):
both cards' prefill FA took the same ~10.15 ms per call, and the cards wait for each other after every layer.

- **GRE:** `flash_attn_ext_f16<256,256,32,2>` (the stock AMD rule; RDNA3_0 is exempt from the split-aware GQA rule since
  the issue #30 work in September). With #31746 (Q streamed from LDS, `nbatch_fa` 32, sched barriers; 21 lines in
  `fattn-mma-f16.cuh`) its register spills drop from 720 VGPRs / 1,312 B scratch to 30 / 128 B and the call goes from
  10.16 to **6.98 ms (−31 %, the PR's own 0.695× on ROCm 10.1)**. But then the GRE waits ~3 ms per call for the 9070,
  so prefill doesn't move.
- **9070:** under `-sm tensor` `fattn.cu:313` takes the split-aware rule (`gqa_ratio > 4` → `ncols2 = 8`), so it runs
  `<256,256,8,8>` and **pads the GQA group of 6 to 8: a quarter of its prefill attention work is padding** (256 blocks of
  64 columns per launch at ub 1024 instead of 192). The stock rule would pick `<256,256,32,2>`, the same instance the GRE
  uses, which already compiles and runs on gfx1201 (single-card runs take it).

Your own measurements in `archive/work/issue-30-mtp-decode-regression/MEASUREMENTS.md` (lines 346–350) already hint at
this: on 2× gfx1201 with a **q8_0** cache, `ncols2 = 2` beat 8 (1013.3 vs 996.3 t/s); the split-aware default was
tuned on 3 cards with an f16 cache.

## The change

1. #31746 applied as is (it is gated to RDNA3 by `!is_rdna4` / `#if defined(RDNA3)`).
2. An opt-in switch that lets RDNA4 keep the stock rule under tensor split (3 lines of logic):

```cpp
static const bool rdna4_gqa_stock = [] {
    const char * e = getenv("GGML_CUDA_FA_RDNA4_GQA_STOCK"); return e != nullptr && atoi(e) != 0;
}();
const bool tensor_parallel = ggml_get_fa_tensor_parallel() && !GGML_CUDA_CC_IS_RDNA3_0(cc) &&
    !(rdna4_gqa_stock && GGML_CUDA_CC_IS_RDNA4(cc));
```

Decode and verify are not touched (the band branch returns before line 313; widths ≤ 8 go to the band or tile
kernels).

## Results

`llama-bench -p 4096 -b 4096 -ub 1024`, two alternating rounds, fresh process per arm, tok/s:

| | depth 0 | depth 32768 | depth 81920 |
|---|---|---|---|
| r368 as is | 1,155.0 / 1,153.2 | 869.8 / 868.8 | 623.0 / 620.8 |
| r368 + #31746 + RDNA4 stock GQA | 1,162.2 / 1,158.9 (+0.6 %) | 908.4 / 911.3 (+4.7 %) | 667.9 / 665.2 (+7.2 %) |

The gain grows with depth, as attention's share does. Each fix alone (measured on top of an experimental two-lane
prefill, so not in this table): the 9070 switch alone +0.7 % / +0.8 %; both together +1.8 % at depth 0 and **+11.7 % at
32k** over the same build without them.

## Quality

- Perplexity, WikiText-2 test, 40 chunks of 2,048: r368 6.0090 ± 0.073 (ub 512), 6.0086 (ub 1024); with both fixes
  6.0002; with #31746 alone 6.0040 (these two at ub 512 on top of the two-lane prefill, which is bit-exact against
  r368 at the same ubatch).
- KLD against r368 (7 chunks, ub 512): both fixes 0.0185, #31746 alone 0.0225, the 9070 switch alone 0.0186. **The same
  as r368 against itself with only the ubatch changed** (ub 1024: 0.0211, ub 256: 0.0207), so this is the model's
  normal sensitivity to a different summation order, not a defect. (With the fp32 chunked GDN kernel, `GGML_CUDA_GDN_CHUNKED_BF16=0`, the ub-only control is still 0.0173, so it
  is not mainly the bf16 GDN prefill either.)
- `test-backend-ops -o FLASH_ATTN_EXT -p hsk=256`: 930/930 on both cards.

Raw logs and scripts are available if useful.

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-28</span></p>

Thanks Marvin, this was a good report and both halves are now in the delivery as **r372** (`v18-919794500-r372`, tag pushed, fork branch refreshed to `5e844cbc6`).

I reproduced the RDNA4 half on a homogeneous pair of R9700s (gfx1201), which is worth saying out loud: the mixed pair showed it first only because the slow card is the same card. Your model architecture is the one I have on hand (Qwen3.8-27B is `qwen35`, head 256, 24/4 heads, so a GQA group of 6), and with `pp4096 -ub 1024`, q8_0 KV, two alternating rounds per arm:

| arm | d0 | d32768 | d81920 |
|---|---|---|---|
| 2 x R9700, `-sm tensor`, split-aware `ncols2` (old default) | 2509.7 | 1752.3 | 1211.1 |
| 2 x R9700, `-sm tensor`, stock divisor rule (new default) | 2536.9 | 1852.3 | 1295.5 |
| | +1.1 % | +5.7 % | +7.0 % |
| 3 x R9700, f16, old default | 2403.4 | 1688.5 | 1191.8 |
| 3 x R9700, f16, new default | 2445.0 | 1792.4 | 1270.5 |
| | +1.7 % | +6.2 % | +6.6 % |

Your note about `archive/work/issue-30-mtp-decode-regression/MEASUREMENTS.md` was exactly right, and it is now more than a hint: at the r285 tuning point itself (3 devices, f16, `pp150000`, `-ub 512`) the ranking has inverted. That measurement read 1219.9 for the generic rule against 1152.3 for the AMD rule, and on the current tree the same point reads 996.7 against 1086.5 (+9.0 %). Two months of block work moved the balance, so the split-aware rule is now kept only as the A/B arm behind `GGML_CUDA_FA_RDNA4_GQA_STOCK=0`.

Two scope decisions you should know about:

1. The RDNA4 switch is default on (a tested win is on by default here, env vars only turn features off).
2. The #31746 row is gated to RDNA3_0 (gfx1100/1101/1102). RDNA3_5 already has its own Strix Halo tuned row in this tree and your PR does not measure that part, so I did not let it take over there.

On gfx1100 (RX 7900 XTX, 27B Q4_K_M, q8_0, ABBA over two rounds): neutral at depth 0, 863.6 to 918.0 t/s at 32768 (+6.3 %), 604.1 to 672.2 at 81920 (+11.3 %), and `test-backend-ops -o FLASH_ATTN_EXT -p hsk=256` reads 906/906 with the new row.

Purity, since a prefill `ncols1` change is not bit-identical (it keeps `ncols` and therefore the per-column KV partition, but `ntiles_x = ceil(n_q/ncols1)` feeds the parallel-block search, so the number of partial KV blocks moves):

* 3 x gfx1201, q8_0: mean KLD 0.000542 / same-top-p 98.81 % against the split-aware arm, with a same-kernel `-ub 256` control of 0.000581 / 98.83 % measured on the spot.
* 3 x gfx1201, f16: 0.000529 / 98.92 % against a control of 0.000580 / 98.86 %.
* gfx1100: 0.000051 / 99.71 % against a control of 0.005210 / 95.90 %.

So this is the model's normal summation-order sensitivity, which is what you saw too (0.0185 against a 0.0207 to 0.0211 ubatch control). Same-seed greedy text is identical between the arms on 3 devices for both KV types, at a verify width of 9, and on 2 devices. The one text move is the gfx1100 f16 arm at a 1818-token prompt (it flips deterministically on each build), which sits inside that 5e-5 KLD; the q8_0 arm on that box is unchanged.

What I did not do: force the stock rule wholesale for every GQA ratio. It is neutral where the group already divides (4B head-256 gqa 4, 35B-A3B head-128 gqa 4, Gemma4-31B head-512 gqa 2), so the zero-padding rule is what is being shipped, not a different split policy.

Credit is in the patch, not just in the docs: the block 05 commit carries `Co-authored-by: ravel7524` for #31746 and `Co-authored-by: Marvin Johanning` for the switch and the diagnosis, and `CONTRIBUTORS.md` has a row for each.

If you get a chance to run r372 on the 9070 + 7900 GRE pair, I would like the confirmation numbers, especially at 32k and beyond, since that is the shape where the two halves stack. Details are in `patches/README.md` (block 05), `INVARIANTS.md` r372 and `DIAGNOSTIC.md` / `ENVIRONMENT.md` section 33. Closing this as fixed; reopen or comment if the pair reads anything unexpected.

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

