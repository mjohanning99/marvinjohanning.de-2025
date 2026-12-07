---
layout: default
title: "Issue #374 — RDNA3: Q5K decode has no dense VDR4 path (Q4K does), and Q6K prefill still goes to dequant + rocBLAS above 128 tokens — marvinjohanning.de"
description: "Hiya stew! I was once again experimenting a bit. I have been toying around with making my own quants and noticed that those that had a large amount of…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#374](https://github.com/stew675/llama-cpp-rdna-boosts/issues/374) — RDNA3: Q5_K decode has no dense VDR4 path (Q4_K does), and Q6_K prefill still goes to dequant + rocBLAS above 128 tokens

**closed** 2026-11-26 · landed as [d829586b6d](https://github.com/stew675/llama-cpp-rdna-boosts/commit/d829586b6d404d2549e980eadeedf004f476f079) (2026-11-27) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/374)


## The report

Hiya stew! I was once again experimenting a bit. I have been toying around with making my own quants and noticed that those that had a large amount of Q5_K in it were slower than I expected. Part of that is just more bytes, but I wanted to see if there was another reason. I had my agent look into it and it looks as though this is an RDNA3 thing (since one of my cards is RDNA3): Q5_K is missing a fast path that Q4_K already has. Adding it made Q5_K's kernel 25–41 % faster on my GRE and my Q5 quant writes about 3–4 % faster. Additionally, I figured out that a small change in the Q6_K path improved my own prompt reading by about 6.2%. Both might be something for you to look into! Below the writeup of my agent:

---

*Written by an LLM for @mjohanning99*

Two separate RDNA3 (gfx1100) findings. Neither is a correctness problem; both are about a quant type taking a slower path on RDNA3 than the types around it.

## Setup

RX 9070 (gfx1201, PCIe 4.0 x16) + RX 7900 GRE (gfx1100, B550 chipset, PCIe 3.0 x4), `-sm tensor`, 9070 first, 50:50, ubatch 1024, `-fa on`, q8_0 KV, `GGML_CUDA_ALLREDUCE=q8ce`. ROCm 10.1 runtime. Model: Swift 1.5 Qwen3.8-27B in several self-made quants (dense, `qwen35` with MTP). Kernel timings and the patched build on rdna-boosts r353 (unchanged in r366); "before" end-to-end numbers on r325, the engine we ran until 26 November.

## 1. Q5_K decode (MMVQ) on RDNA3: Q4_K has a dense VDR4 path, Q5_K doesn't

`test-backend-ops perf -o MUL_MAT`, the 27B decode shape m=4096, k=14336, µs per call (n = tokens per call; MTP verify is n ≈ 5–6). The 33 MB matrix fits the 64 MB Infinity Cache, so this shows kernel efficiency rather than VRAM bandwidth:

| type | bpw | GRE n=1 | GRE n=5 | GRE n=8 | 9070 n=1 | 9070 n=5 |
|---|---:|---:|---:|---:|---:|---:|
| q4_K | 4.50 | 22.6 | 51.3 | 72.9 | 62.3 | 76.8 |
| **q5_K** | 5.50 | **36.5** | **94.2** | **134.9** | 67.5 | 92.5 |
| q6_K | 6.56 | 31.6 | 67.2 | 98.4 | 90.9 | 96.6 |
| iq4_xs | 4.25 | 22.2 | 49.4 | 75.0 | 61.4 | 64.9 |

On the GRE, Q5_K takes 60 % longer than Q4_K at n=1 and is slower than Q6_K at every width, although Q6_K has more bits. The 9070 doesn't show this.

**Where it comes from.** `get_vdr_mmvq_dense()` in `mmvq.cu` picks the dense VDR4 kernel `vec_dot_q4_K_q8_1_vdr4_dense` for Q4_K on `RDNA3_0` (and on RDNA4 with `GGML_HIP_RDNA4_Q4K_DENSE_VDR4`): 32 values per step, one integer dot chain and one scale per sub-block. Q5_K has no such variant and falls back to `get_vdr_mmvq()`, i.e. `VDR_Q5_K_Q8_1_MMVQ 2` from `vecdotq.cuh`: the generic 16-value form.

We know this has history. The old block-10 `VDR=4` boost for Q4_K/Q5_K/Q6_K was reverted in full in September because the 32-element variants lost on the MTP verify widths (the issue-#30 regression, WORKLOG 2026-09-12); Q6_K later got `VDR=2` back on RDNA4/RDNA3_0, and Q4_K got the new dense VDR4 variant on `RDNA3_0` only. Q5_K got neither. On the GRE that dense Q4_K variant is fast at the verify widths too (51 µs at n=5, 73 at n=8 in the table above), so the dense form doesn't seem to have the old verify problem on RDNA3 — which is why we think a dense Q5_K counterpart is worth a try. It still needs a measurement at n=2..8 before anyone trusts it. (The `RDNA3_0` comment in `calc_nwarps()`, "Q2_K / Q5_K / IQ4_XS regress in full quant sweeps", is about warps per block, a different knob.)

**Proposed fix.** A `vec_dot_q5_K_q8_1_vdr4_dense`: the Q4_K VDR4 dense kernel plus the fifth bit (Q5_K is Q4_K's layout plus the `qh` high bits). Like the Q4_K one, it changes the K partition, so greedy text would change slightly (summation order), not the arithmetic of each block. Selected in `get_vdr_mmvq_dense()` for `RDNA3_0`, and for RDNA4 only behind a build flag, mirroring `GGML_HIP_RDNA4_Q4K_DENSE_VDR4`.

**We have now built and measured it** (26 November, on r353), together with a second, related gap: Q5_K and IQ4_XS get
1 row per block on `RDNA3_0` at verify widths, while Q4_K (`GGML_MMVQ_RDNA3_Q4K_WEIGHT_RPB`) and Q6_K get 2. We gave both
2 rows (`calc_rows_per_block_weight()` in `mmvq-rdna-params.cuh`, opt-in defines `GGML_MMVQ_RDNA3_Q5K_WEIGHT_RPB` /
`GGML_MMVQ_RDNA3_IQ4XS_WEIGHT_RPB`; rows are independent, so bit-identical). Built with the dense Q5_K kernel and both
row defines at 2:

| GRE, µs per call (m 4096, k 14336) | n=1 | n=2 | n=5 | n=8 |
|---|---:|---:|---:|---:|
| Q5_K before → after | 36.5 → **27.5** | 50.7 → **31.0** | 94.2 → **61.2** | 134.9 → **79.5** |
| IQ4_XS before → after | 22.2 → 22.2 | 27.0 → **25.2** | 49.4 → **39.9** | 75.0 → **57.4** |
| Q4_K, Q6_K (unchanged, control) | ±0.4 % | | | |

So Q5_K is now faster than Q6_K at every width, and the old verify-width problem of the September VDR=4 boost does not
show up with the dense form. The 9070 is unchanged (same binary timings to 0.1 µs). `test-backend-ops test -o MUL_MAT`:
2692/2692 on both cards (its shapes are small, m = 16, so they mainly cover the new dot product, not the multi-row path).

End to end, `llama-server` with MTP (`draft-mtp-adaptive,ngram-mod`, draft cap 5), four greedy requests (prose, code, 39k
and 80k tokens deep), writing tok/s:

| Model | r325 (before) | r353 + these patches (after) |
|---|---|---|
| Swift 1.5 27B, our Q5_K_M-style quant (40 % Q5_K) | 56.8 / 74.2 / 75.1 / 55.4 | 58.7 / 74.3 / 78.1 / 57.6 (+3.3 / +0.1 / +4.0 / +4.0 %) |
| base Qwen3.8-27B Q4_K_XL (54 % Q5_K, 22 % IQ4_XS), against r353 | 64.4 / 78.9 / 79.7 / 57.1 | 64.6 / 82.8 / 80.6 / 58.4 |

(The second row compares against plain r353; its MTP acceptance was 1–5 points lower after, because the new dot product
changes the summation order and so the greedy text, and it was still faster.) Prompt reading is unchanged. The after
column also includes our fix for a separate r353 regression in the verify-band fusion gate (another issue).

The patches are small (about 120 lines for the kernel, a few lines for the rows); happy to send them as a PR or a diff,
whichever you prefer, or to test your version.

## 2. Q6_K prefill (MMQ) on RDNA3: dequant + rocBLAS above 128 tokens

`ggml_cuda_should_use_mmq()`: `case GGML_TYPE_Q6_K: return ne11 <= (GGML_CUDA_CC_IS_RDNA3_0(cc) ? 128 : 256);` (upstream code, still the same in r353 and r366). At ubatch 1024 the GRE therefore always dequantises Q6_K and hands it to rocBLAS, while RDNA4 always uses MMQ.

A `rocprofv3 --kernel-trace` of a 2,048-token prefill (r249, ROCm 7.2.4, Swift Q4_K_M with 79 Q6_K tensors): the GRE's Q6_K matmuls took **297 ms** (`Cijk_Alik_Bljk_HB` 269 + `dequantize_block_q6_K` 14 + converts 14), against about 122 ms for `mul_mat_q<Q6_K>` on the 9070. In a tensor split every layer waits for the slower card, so that time counts in full.

The switch we have been running since 10 November (opt-in, unset = unchanged; it only selects the existing MMQ kernel, which is already compiled for gfx1100 and used for small batches):

```cpp
case GGML_TYPE_Q6_K:
    {
        static const bool q6k_mmq = [] { const char * e = getenv("GGML_CUDA_Q6K_MMQ"); return e && atoi(e) != 0; }();
        if (q6k_mmq) { return true; }
        return ne11 <= (GGML_CUDA_CC_IS_RDNA3_0(cc) ? 128 : 256);
    }
```

With it, the GRE's Q6_K takes 161 ms instead of 297, no rocBLAS GEMM or dequant kernel is left in the trace, and prefill goes up **6.2 %** (`llama-bench -p 4096`, r249). Decode is unchanged. On the GRE alone, the fork's MMQ was 14–54 % faster than rocBLAS at batch ≥ 512 on the 27B's shapes. Prefill-logit gate against stock r249: mean KLD 0.00278, same top-1 97.86 % (the same level as a pure reordering such as `GGML_CUDA_MMF32=1`: 0.00275 / 97.72 %). `GGML_CUDA_MMQ_J_MAX` 96/64/48 was 3–8 % slower, so the default tile is right.

**Proposed fix.** Either our opt-in switch, or simply raising the RDNA3_0 threshold for Q6_K (we've only measured one gfx1100 in a split, so we'd leave the default to you).

## What we haven't verified

- The Q5_K kernel and the rows on the 9070 (the RDNA4 define exists but was not built or measured), on RDNA3.5, and on other RDNA3 cards.
- Q6_K on r325/r353 with the current kernels: our numbers are from r249. The switch has run in our server since 10 November without problems.
- Other RDNA3 cards (7800 XT, 7600, 780M) and RDNA3.5; and a single GRE without a split (where the GRE is not the pacing card, the gain should be smaller).

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-27</span></p>

Thanks Marvin, both findings were worth the time. Here is what happened with each, and what shipped.

## 1. Q5_K dense VDR4: confirmed, fixed

You were right: `get_vdr_mmvq_dense()` gave Q4_K a 32 element dense dot product on RDNA3_0 and left Q5_K on the
generic 16 element form, and Q5_K and IQ4_XS were also short of the 2 rows per block that Q4_K and Q6_K take at
the verify widths. Both landed, and your kernel idea is what shipped: `vec_dot_q5_K_q8_1_vdr4_dense` is the Q4_K
dense kernel plus the fifth bit. It is an exact integer reordering of the MoE VDR4 kernel's two half chains
(same scale, same d8), so it costs nothing in purity.

Shipped at **r368** in three blocks: block 07 has the kernel (default on RDNA3_0, RDNA4 behind
`-DGGML_HIP_RDNA4_Q5K_DENSE_VDR4` mirroring Q4_K's flag), block 08 has the rows (bit identical, it is a row
block decomposition), block 10 has the host VDR and the dispatch case (the two sides have to agree on the
partition).

Numbers on my box, one gfx1100 (RX 7900 XTX, ROCm 10.2), 27B UD-Q4_K_M, `test-backend-ops perf -o MUL_MAT`,
m 4096 k 14336, us/call:

| type | n=1 | n=2 | n=5 | n=8 |
|---|---|---|---|---|
| q5_K before | 33.01 | 44.57 | 81.15 | 115.09 |
| q5_K after | 22.23 | 27.20 | 51.08 | 70.21 |
| iq4_xs before | 18.39 | 24.95 | 43.39 | 63.84 |
| iq4_xs after | 18.40 | 22.06 | 34.84 | 47.37 |

Q4_K and Q6_K are the controls and moved by less than 0.5 percent. The model's own Q5_K shapes gain the same
~29 percent at n=1, for example m 10240 k 5120 28.87 to 20.21 us.

**End to end it is not the same story, and you should know why before you benchmark it.** Single stream decode on
the 27B moved by only 0.85 percent (tg128 44.44 to 44.82), while `llama-batched-bench -npl 1,4,8` reads +0.9,
+3.4 and +14.7 percent at B=1, 4 and 8. The reason is that the 40 MB matrix in the microbenchmark fits in the 96
MiB Infinity Cache, so that kernel is instruction bound, while a 27B model's 15.3 GiB of weights are not: at one
column decode is sitting at the DRAM roof and the Q5_K tensors were already there. At B=8, or in a verify batch,
eight columns share one weight read, the shape goes back to instruction bound, and the win lands. So this is a
batched and verify win on a big model, and a bigger win on anything whose working set fits the cache.

Gates: `test-backend-ops test -o MUL_MAT` 2753/2753, `test-logits-width-probe` PASS with worst maxdiff 0 on f16,
q8_0 and bf16 caches at P 512 and 3584, prefill logit KLD 0.000000 with 100 percent same top-1, and a Q8_0 model
(the 9B) is byte identical. Greedy text does move once on RDNA3_0, which is the documented association order
class, two of my six prompt arms are unchanged, and gfx1201 and gfx1151 are untouched.

## 2. Q6_K prefill: real against upstream, but the delivery already covers it above 512 tokens

Your reading of `ggml_cuda_should_use_mmq()` is exactly right and that line is still upstream's. What neither of
us noticed is that it is not the path taken in the delivery above 512 tokens: block 06's MMB dense tile is
dispatched before MMQ and claims every dense quantized GEMM there. `GGML_CUDA_GCDBG=1` on the 27B:

```
-ub 256 : mmq=10144  cublas=672     (672 rocBLAS GEMMs, the Q6_K ones)
-ub 512 : mmb=7888                  (0 cublas, 0 mmq)
-ub 1024: mmb=3944                  (0 cublas, 0 mmq)
```

Your profile was r249, which predates the MMB dense tile, so the 297 ms you saw is what r249 did. On r367/r368 the
same ubatch 1024 shape never reaches rocBLAS.

That leaves the 129 to 511 band, and there your switch is worth having. It shipped as an opt-in,
`GGML_CUDA_Q6K_MMQ=1`, because on my card it is a wash rather than a win: pp4096 at `-ub 256` 1026.2 (off) vs
1027.9 (on), `-ub 384` 1091.2 vs 1093.4, and the Q6_K GEMMs themselves are within noise (m 2560 n 512 k 6144:
293.4 us rocBLAS vs 297.2 us MMQ; m 5120 n 512 k 17408: 1860 vs 1877). It also moves prefill numerics a little,
mean KLD 0.005112 with 96.01 percent same top-1 against the rocBLAS arm at `-ub 256`, which is a family switch
rather than rounding level, so making it the default for every RDNA3_0 card was not justified by my box.
Your GRE saw 297 ms become 161, so the switch is there for exactly that card class. If you want it on by default,
say so and I will flip it with your GRE numbers as the evidence.

Two things I could not verify and would take your help with: the RDNA4 define
(`-DGGML_HIP_RDNA4_Q5K_DENSE_VDR4`) is built and inert here but unmeasured, since this box has no gfx12, and I
have no 7800 XT / 7600 / 780M to test the rows on. Your GRE result is the only non 7900 XTX datapoint I have.

## Released

r368 is tagged and pushed (tip `af7a57ba`, tree `bc7898a2c`, 19 patches), the fork's `rdna-boosts` branch is
re-cut from it, and the container images are being rebuilt on the worker. Records, with every table and both
builds, are in `archive/work/issue-374-kquant/README.md`; the invariants are `INVARIANTS.md` r368 and
`GREEDY-PURITY.md` 111, and the switch is `ENVIRONMENT.md` 30.

Happy to add you as co-author on the block commits if you would like the credit, and thanks for doing the
measurement work first. It made this a review rather than an investigation.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">MJ</span> <b>@mjohanning99</b> <span class="orion-quiet">· 2026-11-27</span></p>

Thank you! If you'd like to add me as co-author I'd definitely appreciate it. Thank you for the fast turnaround as always and all your effort!

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">DA</span> <b>@DanoPTT</b> <span class="orion-quiet">· 2026-11-27</span></p>

Here are the gfx12 numbers you asked for on `-DGGML_HIP_RDNA4_Q5K_DENSE_VDR4`. I also tried the same 32-element dense form for Q6_K on RDNA4, and the patch is below in case it's useful.

**Setup:**
- **Hardware:** R9700 (gfx1201, 32 GB), Windows 11, ROCm 10.2.0 runtime.
- **Build:** r368 (`af7a57ba`) plus our 11 carry patches. Three builds differ only in the flags:
  - **base:** no flags.
  - **Q5K:** `-DGGML_HIP_RDNA4_Q5K_DENSE_VDR4`.
  - **Q5K+Q6K:** Q5K plus the local Q6_K patch below.
- **Model:** Qwen3.8-27B UD-Q5_K_XL. It is dense with an MTP head and has 174 Q5_K, 184 Q6_K and 130 Q8_0 tensors.
- **Server:** `-np 2 --kv-unified`, q8_0 KV, ctx 262144, MTP draft, HIP graphs on.

## Kernel: `test-backend-ops perf -o MUL_MAT`

The shapes are the model's own (m×k: 1024×5120, 6144×5120, 10240×5120, 12288×5120, 17408×5120, 5120×6144, 5120×17408, plus 2560×6144 and 4096×14336). Each comparison was run in the order A F F A. The table shows the mean time change across those shapes; negative means faster.

| n | Q5_K (Q5K vs base) | Q6_K (Q5K+Q6K vs Q5K) | Q4_K / IQ4_XS (controls) |
|---|---|---|---|
| 1 | −24 % | −20 % | +0.3 … +1.9 % |
| 2 | −30 % | −13 % | |
| 3 | −33 % | −22 % | |
| 4 | −31 % | −26 % | |
| 5 | −28 % | −24 % | |
| 6 | −33 % | −32 % | |
| 7 | −30 % | −28 % | |
| 8 | −30 % | −32 % | |

- **Correctness:** `test-backend-ops -o MUL_MAT` gave 92/92 OK for q5_K and 163/163 OK for q5_K + q6_K.
- **Q5_K on gfx12** gets about the same as you measured on gfx1100. The Q4_K/IQ4_XS drift is the same in both runs (+0.3 to +1.9 %), so I read it as warm-up rather than a real effect.
- **Q6_K** gains on every shape except the 248320×5120 output, which stays at 0 % because it is DRAM bound.
- **Caveat:** the microbenchmark is cache resident (effectively above 1 TB/s), so these numbers are an upper bound.

## End to end on the server

Each test started a fresh server. The prompts were greedy: a short code prompt, a 4k and a 19k code-review prompt, two concurrent ~4k requests (np2), and a 92k prefill followed by 256 tokens. Both flags change the summation order, so single-stream greedy text changes once, and that moves MTP acceptance in both directions. Raw tg is therefore misleading. Instead I compare the time per decode step: `eval_ms × mean_len / n_tokens`.

| prompt | Q5K vs base (A F F A ×2) | Q5K+Q6K vs Q5K (A F F A ×2) |
|---|---|---|
| short | −0.1 % | −1.1 % |
| 4k | −1.0 % | −1.1 % |
| 19k | −0.8 % | −0.3 % |
| 92k + gen | −0.6 % | −0.6 % |
| np2 stream 1 / 2 | −5.0 / −3.2 % | −2.4 / −1.3 % |
| 151k + 256 gen (A B C C B A, separate run) | −0.1 % | −0.7 % |

At 151k (150 777-token prompt, the same server settings) the absolute numbers are:

| build | prefill | tg (MTP) | acceptance | step | text |
|---|---|---|---|---|---|
| base | 623–636 t/s | 38.9–39.1 t/s | 57.7 % | 69.24 ms | X |
| Q5K | 623–627 t/s | 38.9–39.2 t/s | 57.7 % | 69.16 ms | X |
| Q5K+Q6K | 623–625 t/s | 43.5 t/s | 67.2 % | 68.70 ms | Y |

- **Q5K at 151k:** the greedy text is byte identical to base, so that row is clean. The kernel gain is gone because at this depth attention over the KV cache takes most of each step.
- **Q5K+Q6K at 151k:** the text changed and acceptance happened to land at 67 % instead of 58 %, which is where the +11 % tg comes from. The step time moves by only −0.7 %.
- **Prefill:** none of the flags change prefill. The first visit (636 t/s) is the usual warm-up outlier.

- **Single stream:** 27B decode on this card sits at the DRAM ceiling, so a 25–30 % faster kernel shows up as about 1 %. That matches your note that the gain is in the verify and batch widths.
- **np2:** the gain is larger here. With Q6K the np2 text was byte identical between arms, so that row is a clean kernel comparison: −2.4 / −1.3 %, with tg about +3 %.
- **Unrelated to the flags:** r368 base against r345 base gave a step time of −4 to −7 % and byte-identical text. Thanks for that one; it is now in production here.

So on gfx1201 the Q5K define is safe and works, but it is a small win for a single stream. I'd keep it opt-in on RDNA4 unless np2/batch is the target, and we aren't enabling it in production for now.

<details><summary>Q6_K dense VDR4 for RDNA4 (local experiment, opt-in <code>-DGGML_HIP_RDNA4_Q6K_DENSE_VDR4</code>)</summary>

This follows the same idea as your Q5_K kernel. One call covers 32 elements (4 ql ints at iqs = 0, 4, …, 28). The low nibbles are one 16-value sub-block and the high nibbles are another, and they share `bq8_offset`, `scale_offset`, `vh_shift` and the q8 int group. Each sub-block is summed in a single integer dp4a chain, then gets one scale multiply and one float fma (|dot| ≤ 65024, × |scale| ≤ 128 < 2^24, so the result is exact). The −32 uses the same `perm` byte table as `vec_dot_q6_K_q8_1_vdr2`. MoE keeps vdr2. I only built and tested it on gfx1201.

```diff
--- a/ggml/src/ggml-cuda/vecdotq.cuh
+++ b/ggml/src/ggml-cuda/vecdotq.cuh
@@ after vec_dot_q6_K_q8_1_vdr2
+#define VDR_Q6_K_Q8_1_MMVQ_DENSE4 4
+
+#if defined(RDNA4) && defined(GGML_HIP_RDNA4_Q6K_DENSE_VDR4) && !defined(GGML_HIP_Q6K_DENSE_VDR1)
+#define GGML_CUDA_Q6K_DENSE_VDR4
+#endif
+
+#if defined(GGML_CUDA_Q6K_DENSE_VDR4)
+static __device__ __forceinline__ float vec_dot_q6_K_q8_1_vdr4_dense(
+    const void * __restrict__ vbq, const block_q8_1 * __restrict__ bq8_1, const int & kbx, const int & iqs) {
+
+    const block_q6_K * bq6_K = (const block_q6_K *) vbq + kbx;
+
+    const int bq8_offset   = 2 * QR6_K * (iqs / (QI6_K/2)) + (iqs % (QI6_K/2)) / (QI6_K/4);
+    const int scale_offset = (QI6_K/4) * (iqs / (QI6_K/2)) + (iqs % (QI6_K/2)) / (QI6_K/8);
+    const int vh_shift     = 2 * ((iqs % (QI6_K/2)) / (QI6_K/4));
+    const int vh_idx       = (QI6_K/4) * (iqs / (QI6_K/2)) + iqs % (QI6_K/4);
+    const int i8           = iqs % QI8_1;
+
+    int vl[4];
+    int vh[4];
+#pragma unroll
+    for (int j = 0; j < 4; ++j) {
+        vl[j] = get_int_b4(bq6_K->ql, iqs + j);
+        vh[j] = get_int_b2(bq6_K->qh, vh_idx + j) >> vh_shift;
+    }
+
+    const int8_t * scales = bq6_K->scales + scale_offset;
+
+    float sumf = 0.0f;
+
+#pragma unroll
+    for (int i = 0; i < QR6_K; ++i) {
+        const block_q8_1 * bq8i = bq8_1 + bq8_offset + 2*i;
+        const int * q8 = (const int *) bq8i->qs + i8;
+
+        int dot = 0;
+#pragma unroll
+        for (int j = 0; j < 4; ++j) {
+            const int vil = (vl[j] >> (4*i)) & 0x0F0F0F0F;
+            const int vi  = vil | __builtin_amdgcn_perm(0, 0x1000F0E0, (vh[j] >> (4*i)) & 0x03030303);
+            dot = ggml_cuda_dp4a(vi, q8[j], dot);
+        }
+
+        sumf += __low2float(bq8i->ds) * ggml_cuda_mul_small(dot, scales[4*i]);
+    }
+
+    return __half2float(bq6_K->d) * sumf;
+}
+#endif
--- a/ggml/src/ggml-cuda/mmvq-vecdot.cuh
+++ b/ggml/src/ggml-cuda/mmvq-vecdot.cuh
-#if !defined(GGML_HIP_Q6K_DENSE_VDR1) && (defined(RDNA4) || defined(RDNA3_0))
+#if defined(GGML_CUDA_Q6K_DENSE_VDR4)
+        case GGML_TYPE_Q6_K:    return moe ? vec_dot_q6_K_q8_1_vdr2 : vec_dot_q6_K_q8_1_vdr4_dense;
+#elif !defined(GGML_HIP_Q6K_DENSE_VDR1) && (defined(RDNA4) || defined(RDNA3_0))
--- a/ggml/src/ggml-cuda/mmvq.cu
+++ b/ggml/src/ggml-cuda/mmvq.cu
@@ get_vdr_mmvq_dense()
     if (q5k_dense_vdr4 && type == GGML_TYPE_Q5_K) {
         return VDR_Q5_K_Q8_1_MMVQ_RDNA3_0;
     }
+#if defined(GGML_HIP_RDNA4_Q6K_DENSE_VDR4) && !defined(GGML_HIP_Q6K_DENSE_VDR1)
+    if (table_id == MMVQ_PARAMETERS_RDNA4 && type == GGML_TYPE_Q6_K) {
+        return VDR_Q6_K_Q8_1_MMVQ_DENSE4;
+    }
+#endif
```

Two things I haven't checked:
- gfx1100. I don't know whether the 32-element form beats your vdr2 unpack there as well.
- Whether the rows-per-block choice for Q6_K at n = 2..8 should change along with it.

</details>

Per-shape tables and logs are available if useful.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-27</span></p>

> Thank you! If you'd like to add me as co-author I'd definitely appreciate it. Thank you for the fast turnaround as always and all your effort!

It looks like you're already on the contributors page.  I've added you to the assignees list here too.  Since this is an issue report, and not a PR, I don't think I can technically add you to the authorship after I've already merged and committed, at least not without cutting a brand new release to do so.

I'll tell you what.  I'll poke at the AI agent to see what it can do to ensure that any code that is contributed by submitters here always get co-authorship on Issue reports where someone's code is provided, as well as on PR's.  This repo is kind of weird because of the way it's structured and it's hard to merge people's stuff in the traditional GitHub sense.

The best way to do it is to file a fork branch on a WIP directory.  That way I'm able to merge the WIP into the delivery repo, and then use that code to cut a patch release from, and that way you get true contributor-ship as per GitHub's way of doing things.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-28</span></p>

@mjohanning99 I've added a new policy to ensure that all contributors are given credit as much as possible within the context of how this repository is organized.  I also pushed r370, which went over the commit history to try to ensure that all contributors were properly tagged.  Please let me know if that suits.

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

