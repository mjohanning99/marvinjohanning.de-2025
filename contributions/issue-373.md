---
layout: default
title: "Issue #373 — r353 dropped RDNA30 from the verify-band fusion gate (ggmlcudashouldfusemulmatvecq), costing gfx1100 1–3 % MTP decode; still in r366 — marvinjohanning.de"
description: "Hi stew! I noticed one more thing during my testing today: a small change that appears to have been around since r353 which has caused a tiny but noti…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#373](https://github.com/stew675/llama-cpp-rdna-boosts/issues/373) — r353 dropped RDNA3_0 from the verify-band fusion gate (`ggml_cuda_should_fuse_mul_mat_vec_q`), costing gfx1100 1–3 % MTP decode; still in r366

**closed** 2026-11-26 · landed as [c8e0c25f4b](https://github.com/stew675/llama-cpp-rdna-boosts/commit/c8e0c25f4b033ea87d645ab826169ec4651128e0) (2026-11-27) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/373)


## The report

Hi stew! I noticed one more thing during my testing today: a small change that appears to have been around since r353 which has caused a tiny but noticeable and reproducible decode regression on my RDNA 3 card. I had my agent look into why that may be, the writeup is below!

---

*Written by an LLM for @mjohanning99*

## What changed

In r325, `ggml_cuda_should_fuse_mul_mat_vec_q()` (`ggml/src/ggml-cuda/mmvq.cu`) let RDNA3_0 into the verify band, as your r95 / PR #192 introduced it:

```cpp
const bool verify_band_arch = GGML_CUDA_CC_IS_RDNA4(cc) || GGML_CUDA_CC_IS_RDNA3_0(cc);
if (tensor->op == GGML_OP_MUL_MAT && dst->ne[1] != 1 &&
        !(verify_band && q8_1_verify && verify_band_arch && dst->ne[1] <= MMVQ_MAX_BATCH_SIZE)) {
```

From r353 on (still in r366, `rdna-boosts-all.patch:71502`), the RDNA3 arm is gone:

```cpp
if (tensor->op == GGML_OP_MUL_MAT && dst->ne[1] != 1 &&
        !(verify_band && q8_1_verify && GGML_CUDA_CC_IS_RDNA4(cc) && dst->ne[1] <= MMVQ_MAX_BATCH_SIZE)) {
```

The other two r95 pieces (`cpy-batch.cu`, `gdn-conv.cu`) still include RDNA3_0, so this looks like it was lost in a merge rather than removed on purpose. The gate decides whether the Q8_1-producing fusions (residual add + rms_norm, rms_norm, GLU, mul, FWHT, the GDN gate/beta epilogue) run at MTP verify widths 2..8; without it, gfx1100 runs them as separate kernels there. r95 measured +3.3 to +3.9 % MTP decode on a single gfx1100 for these.

## Measured

RX 9070 (gfx1201) + RX 7900 GRE (gfx1100, PCIe 3.0 x4 via the chipset), `-sm tensor`, 9070 first, 50:50, q8_0 KV, `GGML_CUDA_ALLREDUCE=q8ce`, ROCm 10.1. `llama-server` with MTP (`draft-mtp-adaptive,ngram-mod`, draft cap 5), four greedy requests (prose, code, 39k and 80k tokens deep), same text in every run. Swift 1.5 Qwen3.8-27B (an IQ4_XS-heavy quant without Q5_K), writing tok/s:

| Engine | prose | code | 39k | 80k |
|---|---:|---:|---:|---:|
| r325 | 67.0 | 78.2 | 81.1 | 66.7 |
| r353 as released | 64.8 | 75.8 | 79.5 | 65.7 |
| r353 + the RDNA3 arm restored (plus two GRE MMVQ changes, see below) | 67.6 | 79.1 | 81.7 | 67.2 |

MTP acceptance was identical in all three runs; prompt reading level (39k: 966 / 976 / 968 tok/s). `test-backend-ops test -o MUL_MAT,RMS_NORM,ADD,MUL` passes on both cards with the arm restored. (The third row also contains two separate GRE changes from our other issue, rows per block for IQ4_XS and a dense Q5_K dot product; the IQ4_XS rows account for the step from r325's level to slightly above it, the gate for getting back to r325.)

## Suggested fix

Restore the line:

```cpp
const bool verify_band_arch = GGML_CUDA_CC_IS_RDNA4(cc) || GGML_CUDA_CC_IS_RDNA3_0(cc);
```

and use `verify_band_arch` in the condition, as in r325. We carry it as an opt-in (`GGML_CUDA_RDNA3_VERIFY_FUSE=1`) only because our patch rules want switches off by default; as a restoration of r325's behaviour it probably belongs back in unconditionally. One thing we did not check: the GDN gate/beta epilogue's verify path is newer than r95, so the width probe on RDNA3_0 would be worth a run.

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-27</span></p>

Fixed in `v18-919794500-r367`. Your analysis was exactly right, including that it looked like a merge loss rather than a removal: `gdn-conv.cu`'s `verify_ok` and `cpy-batch.cu` still had their RDNA3_0 halves and only this predicate was narrowed.

**What happened.** The r353 re-cut rebuilt block 08 from a working chain that had lost the `verify_band_arch` term, and r360's block 10 reflow even changed the function's doc comment to say "on RDNA4 and RDNA3_0 the verify band", so the prose claimed the term while the code tested `GGML_CUDA_CC_IS_RDNA4(cc)` inline. Since that predicate is the single gate a whole family shares, the loss also stood down `GGML_CUDA_FUSE_GATE_BETA_VERIFY` and r304's GDN gate/beta epilogue verify band, two paths newer than r95. That is the part you flagged as unchecked.

**The fix.** `verify_band_arch = GGML_CUDA_CC_IS_RDNA4(cc) || GGML_CUDA_CC_IS_RDNA3_0(cc)` is back and used in the condition, as in r325, and it is default-on (no env switch; `GGML_CUDA_FUSE_Q8_1_VERIFY=0` remains the kill switch for the whole family). It is folded into the block that introduces the predicate (block 08's `ggml-cuda.cu`); block 09's extraction carries it into `mmvq.cu`, where the delivered line lives.

**Measured here** (single RX 7900 XTX, gfx1100, ROCm 10.2.0, 27B Q4_K_M with its embedded MTP head, `ROCBLAS_USE_HIPBLASLT=0`, `LD_LIBRARY_PATH` unset). The A/B is the same binary with `GGML_CUDA_FUSE_Q8_1_VERIFY=0`, which is exactly the pre-fix predicate on gfx1100:

| arm | default | switch off | delta |
|---|---:|---:|---:|
| R reasoning, n=3000 | 80.3 t/s | 77.6 | +3.5 % |
| P prose, n=3000 | 92.3 | 89.5 | +3.1 % |
| C code, n=3000 | 108.0 | 104.9 | +3.0 % |
| K recall, n=3000 | 116.4 | 113.0 | +3.0 % |
| prose, n=700, 3 interleaved rounds | 77.4 / 77.4 / 77.3 | 74.7 / 74.9 / 74.9 | +3.4 % |

Draft acceptance is identical to the last digit on every axis (0.59283, 0.81378, 0.91625, 0.99200), as it should be for a bit-identical fusion, and `--spec-type none` equals `draft-mtp` byte for byte on all four axes. `llama-batched-bench -npp 16 -ntg 32 -npl 1,4,8` with q8_0 KV: B=1 flat (42.87 / 42.82 / 42.85 against 42.86 / 42.74 / 42.84), B=4 +3.3 %, B=8 +1.7 %. Width probe `W=1..8` with `KV=q8_0` passes with identical hashes and maxdiff 0 against both `GGML_CUDA_FUSE_Q8_1_VERIFY=0` and `GGML_CUDA_FUSE_GDN_EPI=0`, so the GDN epilogue verify path you asked about moves no logit either.

For mechanism, on a 35B-A3B with K-quant `ssm_alpha`/`ssm_beta`, `GGML_CUDA_GDN_EPI_LOG=1` now prints `gdn_epi: verify q4_K rows 32 K 2048 tokens 2` on the default arm and prints no verify line with the switch off, so the newer verify path really fires on RDNA3_0 now. On an F32 alpha/beta model the `gate_beta verify f32` line was already there, since that path has its own arch predicate.

Cross-build coherence is clean (r366 and r367 read identical text at 9B and at 27B both plain and MTP), `test-backend-ops -o MUL_MAT,RMS_NORM,ADD,MUL` is 3184/3184, and `gate-prefill-logits.sh` reads 0.000000 / 100.000 % against a base recorded from the r366 build. Full record: `benchmarks/2026-11-26-issue-373-rdna3-verify-band.md`.

The one thing not measured is your exact shape: this box has one gfx1100 card, so there is no two-card `-sm tensor` arm here, and the change is host side and split agnostic. The issue is closed as fixed; if the r367 build does not give you back the r325 numbers on the 9070 + 7900 GRE pair, please reopen with the arm details.

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

