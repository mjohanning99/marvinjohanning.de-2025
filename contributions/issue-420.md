---
layout: default
title: "Issue #420 — Inkling 2 Mini (inkling2loop): the default layer split puts all weights on the first GPU and the looped layers' KV cache on the second (3–5× slower than one card) — marvinjohanning.de"
description: "Hiya stew! I've been wondering why the layer split doesn't work well with Inkling and it seems the cause is a rather simple one? It seems like the mai…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#420](https://github.com/stew675/llama-cpp-rdna-boosts/issues/420) — Inkling 2 Mini (inkling2_loop): the default layer split puts all weights on the first GPU and the looped layers' KV cache on the second (3–5× slower than one card)

**closed** 2026-12-03 · landed as [8bab87e5e2](https://github.com/stew675/llama-cpp-rdna-boosts/commit/8bab87e5e21a098b906e9016c6fb315b12a27cfa) (2026-12-04) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/420)


## The report

Hiya stew! I've been wondering why the layer split doesn't work well with Inkling and it seems the cause is a rather simple one? It seems like the main thing holding it back is the fact that the current implementation doesn't really properly account for the fact that some of the layers are looped and have more cache. Therefore, some of the cache doesn't end up on the same GPU as the layer it belongs to. I had my agent write up a fix for this, see below.

---

Written by an LLM for @mjohanning99

**What happens.** With two GPUs and the default layer split (`-sm layer`, no `-ts`), Inkling 2 Mini is far slower than on either card alone. Measured on r400 (RX 9070 + RX 7900 GRE, IQ3_S from ISTA-DASLab, `llama-bench` pp2048 / tg128, q8_0 cache, ub 512), tok/s at depth 0 / 8,192:

| Set-up | Prompt reading | Writing |
|---|---|---|
| 9070 alone | 1,463 / 1,218 | 58.2 / 56.6 |
| GRE alone | 1,399 / 1,177 | 48.0 / 46.7 |
| both, default layer split | 374 / 351 | 18.6 / 11.5 |
| both, `-ts 5.5,43.5` (split just before the loop) | 1,318 / 1,111 | 50.7 / 49.8 |

A Q4_K_XL file (15.9 GB of weights) did not fit at all with the default split, although the two cards have 32 GB between them. This is probably the slowness you mentioned in discussion #405.

**Cause.** `inkling2_loop` has 24 layers with weights, and layers 6–17 run three times, so `n_layer` is 48: one cache slot per pass. `llama_model_base::load_tensors()` shares out the 48 *slots* over the devices. Only slots 0–23 hold weights, though: slots 24–47 reuse the weights of layers 6–17 (`layer_phys(il)`). So with a 50:50 split all 24 layers' weights land on device 0, and device 1 holds only the KV cache of passes 2 and 3. Every looped layer in those passes reads its weights on one card and its cache on the other.

The code is upstream llama.cpp's, so the same thing should happen without rdna-boosts. We haven't checked that.

**Workaround.** Put the split just before the loop, so each loop layer's weights and cache stay on one card: `-dev ROCm0,ROCm1 -sm layer -ts 5.5,43.5`, which gives layers 0–5 to the first device and the rest to the second. Tensor split and relaxed-tensor are refused for this architecture, so the layer split is the only choice for two cards.

**Proposed fix.** Give `llama_model` a hook that names the layer whose weights a slot uses, have the split count only the layers with weights, and place each slot on the same device as its layer. Every other architecture keeps `layer_weights(il) == il`, so their placement doesn't change. For `inkling2_loop`, `n-gpu-layers` and `tensor-split` then count the 24 layers plus the output.

```diff
--- a/src/llama-model.h
+++ b/src/llama-model.h
@@ struct llama_model {
+    // the layer whose weights cache slot il uses; models that run some layers several times (inkling2_loop) override
+    // it, so the layer split places each slot and its KV cache on the device that holds those weights
+    virtual int layer_weights(int il) const { return il; }
+
--- a/src/models/models.h
+++ b/src/models/models.h
@@ struct llama_model_inkling2_loop : public llama_model_inkling2 {
     int n_layer_phys() const override { return n_phys; }
     int layer_phys(int il) const;
+    int layer_weights(int il) const override { return layer_phys(il); }
--- a/src/llama-model.cpp
+++ b/src/llama-model.cpp
@@ bool llama_model_base::load_tensors(llama_model_loader & ml) {
-    const int i_gpu_start = std::max(n_layer_all + 1 - n_gpu_layers, 0);
-    const int act_gpu_layers = devices.empty() ? 0 : std::min(n_gpu_layers, n_layer_all + 1);
+    int n_layer_place = 0;
+    for (int il = 0; il < n_layer_all; ++il) {
+        n_layer_place = std::max(n_layer_place, layer_weights(il) + 1);
+    }
+    const int i_gpu_start = std::max(n_layer_place + 1 - n_gpu_layers, 0);
+    const int act_gpu_layers = devices.empty() ? 0 : std::min(n_gpu_layers, n_layer_place + 1);
     auto get_layer_buft_list = [&](int il) -> llama_model::impl::layer_dev {
         const bool is_swa = il < n_layer_all && hparams.is_swa(il);
-        if (il < i_gpu_start || (il - i_gpu_start) >= act_gpu_layers) {
+        const int ip = il < n_layer_all ? layer_weights(il) : n_layer_place;
+        if (ip < i_gpu_start || (ip - i_gpu_start) >= act_gpu_layers) {
             ...
-        const int layer_gpu = std::upper_bound(splits.begin(), splits.begin() + n_devices(), float(il - i_gpu_start)/act_gpu_layers) - splits.begin();
+        const int layer_gpu = std::upper_bound(splits.begin(), splits.begin() + n_devices(), float(ip - i_gpu_start)/act_gpu_layers) - splits.begin();
```

**Tested on r400** (same cards, file and settings as above). With the fix, the default 50:50 split places the weights on both cards (5,064 MiB of model on the second), pipeline parallelism comes on, and the answers are correct:

| Set-up | Prompt reading | Writing |
|---|---|---|
| 9070 alone | 1,476 / 1,228 | 58.1 / 56.5 |
| both, default split, before the fix | 374 / 351 | 18.6 / 11.5 |
| both, `-ts 5.5,43.5`, before the fix | 1,318 / 1,111 | 50.7 / 49.8 |
| **both, default 50:50 split, with the fix** | **1,240 / 1,078** | **49.4 / 48.3** |

On our mixed pair, 50:50 is a little slower than the workaround, because the slower GRE now does half the work. What the fix buys is that any split behaves sensibly, and a file or context too big for one card fits without hand placement.

`metis16` re-runs layers in the same way and would need the same override; we have not looked at it.

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-12-03</span></p>

Thank you @mjohanning99 for digging into this.  Investigating Inkling-2-Mini's issues have been on my personal TODO list (not documented) but I just haven't had the time to get to it.  I've first had to fix all the fallout from the horror re-base 2 days ago.

I will get to this, and I truly believe that the issues go even deeper than you've uncovered.  I appreciate the hints and nudges though.  This will make the eventual investigation campaign much smoother.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-12-04</span></p>

Thanks @mjohanning99, this is fixed in r427 (tag `v18-81a22ceb7-r427`), and your diagnosis was exactly right.

**What was wrong.** Confirming your analysis, and it turned out to be wider than one arch. `nanbeige` and `metis16` repeat layers the same way (`il % n_layer_phys`), so all three now provide the hook. Two more things in the same class fell out of it:

- `-ngl` and `tensor-split` divided the 48 slots too: `-ngl 13` reported "offloaded 13/49" and offloaded the wrong layers. They now count the 24 weight layers plus the output layer, so the same command reads "offloaded 13/25".
- `-ncmoe` had the same defect and was *silent*: its tail bound asked for `blk.36..47` on a 24 block file, matched nothing, and hosted nothing at all. `-ncmoe 4` now hosts `blk.20..23`.

That changes your workaround's spelling: `tensor-split` now counts weight layers, so `-ts 5.5,43.5` (slot space) becomes `-ts 6,19` for the same boundary on two cards, or `-ts 6,12,7` for three (prelude, loop core, epilogue plus the output layer).

**Measured here** (two identical R9700s, gfx1201, Inkling 2 Mini Q8_0, q8_0 cache, ub 512, pp2048 / tg128 at depth 0). The pre-fix default split is worse than your report on a larger quant, where it also failed a 6.4 GiB compute buffer allocation:

| arm | pp2048 | tg128 | model buffers |
|---|---|---|---|
| 1 card | 1718 | 39.4 | 26.0 GiB on one card |
| 2 cards, default split, before | 940 | 18.7 | 25.6 + 0.5 GiB |
| 2 cards, default split, after | 1580 | 35.5 | 13.9 + 12.2 GiB |
| 2 cards, split before the loop (`-ts 6,19`) | 1665 | 39.3 | |

There was a second symptom your notes hinted at. With a layer's weights on one card and its KV on the other, llama.cpp's fused op probe prints `layer N is assigned to device ROCm1 but Flash Attention is assigned to device ROCm0` and stands Flash Attention down, so the pre-fix arm did not just move slower: it answered differently (269 vs 283 chars on the same prompt and seed). The gate checks that warning as well as the placement, so a future change cannot quietly reintroduce it.

**What it does not buy, honestly.** A layer split cannot make one sequence faster than one card: the layers are a serial chain, and every boundary adds a copy plus a synchronize. One card reads 1718 / 39.4, the pair reads 1580 / 35.5, so about 0.92x / 0.90x. The loop core is 36 of the 48 layer visits, so a three way split leaves the middle card as the critical path (39.3 t/s, one card's rate), and three concurrent sequences read 66.5 t/s against 90.1 on one card because llama.cpp decodes them in one batched graph, so the stages never overlap. The win is the one you identified: any split now behaves sensibly, and a file or context too big for one card fits two or three. Your own table shows the same shape on the mixed pair.

**Guarding it.** `scripts/gate-loop-layer-split.sh` (gate 55) runs on a two card layer split and requires: every looped cache slot on the card that holds its weights, a real byte split across both cards, no cross device Flash Attention warning, `-ngl` and `-tensor-split` counting weight layers, and two spellings of one placement reading the same text across repeats. It is negative tested against the r426 binary (6 checks fail). `LLAMA_LAYER_WEIGHTS=0` restores the old placement as an A/B and bisect arm (`DIAGNOSTIC.md` 42).

Since the code is upstream llama.cpp's, the same change is also staged as an upstream PR candidate under `upstream/loop-layer-split/`, with `nanbeige` and `metis16` covered and the caveat that neither had a file here to run.

Thanks again for the precise report and the diff. The `layer_weights` hook is what shipped, and the credit is in `CONTRIBUTORS.md`. Closing this as fixed; reopen it if any split still reads wrong on your mixed pair.

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

