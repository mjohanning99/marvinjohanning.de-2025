---
layout: default
title: "Issue #366 — commonsampler: any presence/repeat penalty disables the exact top-k fast path (−5.7 % MTP decode on qwen35 27B); penalties could be handled like logit bias — marvinjohanning.de"
description: "Hiya stew! Thanks again for your work on this fork. I've been working on my own little harness and was adding the ability to pass your own sampler set…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#366](https://github.com/stew675/llama-cpp-rdna-boosts/issues/366) — common_sampler: any presence/repeat penalty disables the exact top-k fast path (−5.7 % MTP decode on qwen35 27B); penalties could be handled like logit bias

**closed** 2026-11-25 · landed as [41b54afa6e](https://github.com/stew675/llama-cpp-rdna-boosts/commit/41b54afa6ea58491d6e81b2b2f0f79b4c4ffba10) (2026-11-25) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/366)


## The report

Hiya stew! Thanks again for your work on this fork. I've been working on my own little harness and was adding the ability to pass your own sampler settings. While testing that, I noticed that with a presence penalty of 0 instead of 0.15, my decode was noticeably and reproducibly faster. I had my agent look into it, and it looks like the fast sampler path is deliberately switched off whenever a presence (or repeat/frequency) penalty is set. It looks like there is a reason for it, but it looks as though it could perhaps be handled differently? And if you do want to keep it, I think it should be made a bit clearer that setting a presence penalty can cost a few percent of decode! Below is my LLM's writeup.

---

*Written by an LLM for @mjohanning99*

## Summary

Any presence, frequency or repeat penalty switches off the S2 exact top-k fast path from #80 (`common_sampler_fast_topk_k()`, `common/sampling.cpp:326-357` at r353), so every sampled token goes back to the full-vocabulary candidate array. With MTP several tokens are sampled per step, and on our machine a presence penalty of 0.15 costs **5.7 % of decode** with acceptance unchanged.

Penalties only change the scores of the tokens in the penalty window (`penalty_last_n`, 64 by default), which is the same shape as logit bias. The fast path already handles logit bias exactly (`set_logits_topk()`, `common/sampling.cpp:186-260`): it takes the raw top *k + 1 + nb*, drops the biased tokens and re-inserts their adjusted values. Could penalties be handled the same way, so that a profile with a penalty keeps the fast path?

## Measurement

- Two cards, `-sm tensor`: RX 9070 (gfx1201) + RX 7900 GRE (gfx1100). r325, `llama-server` router, Swift-1.5 Qwen3.8-27B Q4_K_M, q8_0 KV cache, `--spec-type draft-mtp-adaptive,ngram-mod`, `--spec-draft-n-max 5`.
- Three prompts (an essay, a Python module with tests, a technical explanation), 600 tokens each, three rounds. Each round runs both arms, alternating, on the same server.
- Sampling `temp 0.8, top-p 0.95, top-k 20, min-p 0.03`; the only difference between the arms is `presence_penalty`, set per request.

| `presence_penalty` | decode (mean of 9) | MTP/n-gram acceptance |
|---|---:|---:|
| 0.15 | 69.7 t/s | 57.5 % |
| 0 | **73.7 t/s (+5.7 %)** | 58.1 % |

Per prompt: essay 61.7 → 66.1, code 74.6 → 77.1, explanation 72.9 → 78.1. 8 of 9 pairs faster, one level.

A separate round with Qwen's recommended thinking-mode set (`temp 1.0, top-p 0.95, top-k 20, min-p 0, presence 0`) against the penalty set gave 72.5 against 68.4 t/s, so the temperature itself does not matter for speed; the penalty does. Our workaround is `presence-penalty = 0`, which is also what Qwen's model card recommends for thinking mode. But the non-thinking recommendation for the same models is `presence_penalty = 1.5`, so anyone following Qwen's card for non-thinking use pays this cost.

## Why it looks possible to keep it exact

- `llama_sampler_penalties` changes only the tokens counted in its window: at most `penalty_last_n` distinct tokens (64 by default; with `-1`, i.e. the whole context, the set can be large, and falling back there is fine).
- The change is per token (`src/llama-sampler.cpp:2932-2949` at r353): repeat penalty (`x <= 0 ? x * r : x / r`), then `x -= count * freq + (count > 0) * present`. So the adjusted value of a penalised token can be computed from its raw logit and its count in `token_count`, like `logit + bias`. Today the sampler instead walks every candidate of the full array and does a `token_count` hash lookup for each, which is part of the cost on top of building the array.
- With `nb` = the number of distinct penalised tokens (plus any biased ones), the raw top *k + 1 + nb* still contains the top *k + 1* of the untouched tokens, as in the bias case. The existing 256-token cap (`common/sampling.cpp:645`) would cover the default window.
- What the fast path would need is access to the penalty sampler's token counts at sampling time (the ring buffer of accepted tokens), and the same order of operations as the chain, so the result stays bit-identical.

We have not written this. Happy to test a patch on the mixed gfx1100 + gfx1201 pair.

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-25</span></p>

Thanks for the excellent report, and your agent's analysis was exactly right: `common_sampler_fast_topk_k()` returned 0 for any non-trivial penalties sampler, so every profile with a presence, frequency or repeat penalty sampled from a full-vocabulary candidate array (an array build plus a `token_count` hash lookup per candidate), for every sampled token, and MTP samples several per step.

I reproduced it here before changing anything. On 3x R9700 (gfx1201, `-sm tensor`, Qwen3.8-27B UD-Q4_K_M, `--spec-type draft-mtp`, `top-k 20`), forcing the fast path off with the same sampler settings gives 75.00 t/s against 78.26 t/s with it on, so 4.3% on this box against your 5.7%, with byte-identical text between the two arms.

Fixed in **v18-919794500-r361** as a block 12 amendment, and yes, a penalty is now handled exactly like the logit bias, which is what you suggested:

* A penalty only moves the tokens in its last-n window, so the affected set is the logit bias set plus that window (at most 256 distinct tokens). The raw top `k + 1 + |affected|` still contains the top `k + 1` of the untouched tokens, so nothing else has to be scanned.
* Each affected token's adjusted logit is computed from its RAW logit with `llama_sampler_penalties_apply()`'s own arithmetic, in the chain's order (the logit-bias sampler runs first, so the penalty applies to the biased value), and that is what the ranking uses.
* The `k` tokens handed to the chain still carry their raw logits, so the chain re-applies the bias and the penalty itself. Only the candidate array is smaller, which is why the result stays bit-identical rather than merely close.
* Two read-only accessors (`llama_sampler_penalties_get_params()` and `llama_sampler_penalties_get_window()`) expose the sampler's parameters and its window, so the fast path reads the chain's own state instead of keeping a second copy of the map.

Everything else that moves a logit ahead of top-k still stands the fast path down (DRY, top-n-sigma, an unknown sampler, two penalties samplers in one chain), and a penalty that runs after top-k is deliberately not reproduced, since it changes a set the fast path never saw.

Exactness is the claim, so it is gated rather than assumed. `scripts/gate-fast-topk-penalties.sh` uses `GGML_LF_FAST_TOPK=0` (the full-vocabulary path) as the oracle: presence, repeat, frequency, all three together, a penalty combined with a logit bias, no penalty, and a second model on one GPU all read identical text. The strongest single check: 27B on 3 GPUs with MTP and `--presence-penalty 0.15` reads `3651d4d825b9` on the r360 build (which ran the full path) and on r361 (which runs the fast path). Two new diagnostics make the arms checkable: `GGML_LF_FAST_TOPK_CENSUS=1` reports how many samples took the fast path, how many carried a penalty window and how many fell back, and `GGML_LF_FAST_TOPK_SELFCHECK=1` scores the whole vocabulary the way the chain would and compares it with the fast path's `k` on every sample (its `=2` control swaps two tokens, which must fire and must move the text).

Two honest caveats:

* A window past 256 distinct tokens (a very large `--repeat-last-n`, not the default 64) falls back to the full path per sample. It moves no token, it just costs what it used to. That is documented in `ENVIRONMENT.md` section 27 and `DIAGNOSTIC.md` section 27.
* An adaptive speculator cannot be gated for text, because its draft depth follows the measured rate and differs between two arms, so the gate pins `--spec-type draft-mtp`. Your `draft-mtp-adaptive,ngram-mod` numbers stand on their own.

Getting it: the release is at https://github.com/stew675/llama-cpp-rdna-boosts/releases/tag/v18-919794500-r361 and the personal fork's `rdna-boosts` branch is refreshed to the same tree (`c7a4f0b6c`), so a pull and rebuild is enough. If you get a chance to re-run your harness on the mixed gfx1100 + gfx1201 pair with `presence_penalty 1.5` (Qwen's non-thinking recommendation), I would be glad to hear whether the gap is gone there too. A number that regresses is more useful to me than one that agrees.

Closing this as fixed. If anything still looks off, reopen or file a new issue and I will pick it up.

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

