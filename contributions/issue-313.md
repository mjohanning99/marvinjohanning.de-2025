---
layout: default
title: "Issue #313 — --kv-window aborts on prompt-cache save under -sm tensor (mixed gfx1100 + gfx1201) — marvinjohanning.de"
description: "Hi stew! Thanks again for all your hard work. In my previous PR you mentioned the streamed KV cache, which I had completely forgotten about, so I gave…"
---

<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>

# <svg width="24" height="24" viewBox="0 0 24 24" stroke-width="1.5" fill="none" xmlns="http://www.w3.org/2000/svg"> <path d="M12 21C8.13401 21 5 16.9706 5 12C5 7.02944 8.13401 3 12 3C15.866 3 19 7.02944 19 12C19 16.9706 15.866 21 12 21Z" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 17.5L20 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M19 9.5L21 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 9.5L3 8.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M18 8C18 8 15 9 12 9M6 8C6 8 9 9 12 9M12 9V21" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M5 14H2" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M22 14H19" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> <path d="M6 17.5L4 19.5" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"/> </svg> Issue [#313](https://github.com/stew675/llama-cpp-rdna-boosts/issues/313) — `--kv-window` aborts on prompt-cache save under `-sm tensor` (mixed gfx1100 + gfx1201)

**closed** 2026-11-14 · landed as [fe8cf406e1](https://github.com/stew675/llama-cpp-rdna-boosts/commit/fe8cf406e1c31d3019b18bab2ef6a27a6312b641) (2026-11-14) · [on GitHub](https://github.com/stew675/llama-cpp-rdna-boosts/issues/313)


## The report

Hi stew!

Thanks again for all your hard work. In my previous PR you mentioned the streamed KV cache, which I had completely forgotten about, so I gave it a try on my setup, since it would help me get a larger context too and it’s a great feature! Unfortunately, I ran into an ROCm error when trying to run it on my mixed pair graphics cards.

The server aborts with ROCm error: invalid argument as soon as it saves a slot into the prompt cache, unless I start it with --cache-ram 0 and thereby disable cram entirely.

I saw that in an earlier commit you came across a similar error, so perhaps they are related (commit `r204` and your `hipMemcpy2DAsync` error). This seems to be a problem with tensor split and using two architectures. Layer split with my cards works, just tensor split breaks. It works fine on each card individually (9070 alone and 7900 GRE alone), just not when combined in tensor split. Card order does not matter in tensor split, it fails with both `ROCm1,ROCm0` and `ROCm0,ROCm1`.

Also, just as an aside, on my setup the decode drops quite a lot once the context is past the window, more than in your numbers. Probably because my PCIe link is quite terribly slow, to be frank haha If you're interested in some concrete numbers for this, they're at the bottom ! But that is not related to this issue per se. I just thought it might be a good addition for the README so that folk with less optimal setups have something to perhaps compare to!

Again, if you need me to test anything else or if I maybe setup the KV streaming wrong I'd be glad to run some more tests! Thank you.

Below is the LLM-assisted write-up with all the details. As always, if you'd like me to run further tests, I'd be happy to.

---

## The crash

**Setup:** RX 9070 (gfx1201, PCIe 4.0 x16) + RX 7900 GRE (gfx1100, PCIe 3.0 x4 through the chipset), Linux 7.3.3
(CachyOS), **stock r279** (`f61ac4bd8`, built from the release with ROCm 7.2.4, run on the ROCm 10.1 runtime;
no tuning variables set).
Model Qwen3.8-27B Q4_K_M, `-ctk q8_0 -ctv q8_0 -fa on -np 1 -ub 1024`, no MTP.

**Reproduction:** start the server with a window, send one long prompt (about 10,800 tokens), then send any
different prompt. Handing the slot to the second request saves the first one into the RAM prompt cache, and the
server aborts there:

```
llama-server -m Qwen3.8-27B-Q4_K_M.gguf -dev ROCm1,ROCm0 -sm tensor -c 65536 -ctk q8_0 -ctv q8_0 \
    -ngl 99 -fa on -np 1 -ub 1024 --jinja --kv-window 32768
```

```
ROCm error: invalid argument
  current device: 1, in function ggml_backend_cuda_buffer_get_tensor_2d at ggml/src/ggml-cuda/ggml-cuda.cu:2445
  hipMemcpy2DAsync(pin, size, (const char *) tensor->data + offset + e0 * stride_tensor, stride_tensor, size, n, hipMemcpyDeviceToHost, ((hipStream_t)2))
```

```
#5  ggml_backend_cuda_buffer_get_tensor_2d
#6  ggml_backend_cuda_kv_region_get_tensor_2d
#7  ggml_backend_tensor_get_2d
#8  ggml_backend_meta_get_tensor_impl
#9  ggml_backend_tensor_get_n
#11 llama_io_write_host::~llama_io_write_host
#13 llama_context::state_seq_get_data
#14 server_slot::prompt_save
#15 server_context_impl::get_available_slot
```

Nothing had spilled yet at that point (about 10,800 of 32,768 window cells used). No GPU fault in the kernel log.

**What I tried** (same command, one change each, stock r279):

| Arm | Result |
|---|---|
| tensor split, no window | OK |
| tensor split, `--kv-window 32768` | **abort** (device 1, the first listed) |
| the same with the GRE listed first (`-dev ROCm0,ROCm1`) | **abort** (device 0, again the first listed) |
| the same with `LLAMA_STATE_ASYNC=0` | **abort**, identical line and stack |
| tensor split, `--kv-window 8192` (cells already spilled at the save) | **abort**, identical |
| tensor split, `--kv-window 32768`, `GGML_CUDA_BOUNCE_MIN=0` | **abort**, now in the plain 2-D copy (`ggml-cuda.cu:2454`, `hipMemcpy2DAsync(data, stride_data, …)`) |
| tensor split, `--kv-window 8192`, `GGML_CUDA_BOUNCE_MIN=0` | **abort**, same plain 2-D copy as the row above |
| tensor split, `--kv-window 32768`, `--cache-ram 0` | OK (no slot save) |
| layer split, `--kv-window 32768` | OK |
| 9070 alone, `--kv-window 32768` (IQ4_XS, `-c 40960`) | OK |
| 7900 GRE alone, the same | OK |

The window was set explicitly (no `--fit`), and every windowed run logged `WINDOWED KV ENABLED: the newest 32768 of
up to … cells stay in VRAM`.

**Where I think it is** (reading the code, not verified): under `-sm tensor` the save reads each device's slice with
`ggml_backend_tensor_get_2d`, and `ggml_backend_cuda_kv_region_get_tensor_2d` checks the range and hands it straight
to `ggml_backend_cuda_buffer_get_tensor_2d`. So the source of the 2-D device-to-host copy is the window's VMM-mapped
range, and ROCm rejects it, whether it goes through the pinned bounce (#147) or, with `GGML_CUDA_BOUNCE_MIN=0`,
straight into the caller's buffer. Layer split and a single card presumably don't take this 2-D path, which would
fit them working. Your r204 notes describe the same error in the batched save (`hipMemcpy2DAsync` `invalid argument` from a
region range, fixed by routing the region-backed directions through the region's own copy). With
`LLAMA_STATE_ASYNC=0` the abort is unchanged, so this looks like a neighbouring path that still reaches the plain
2-D copy. Your notes also say the tensor-split save passed on two identical R9700s, while here it fails on one card of
each architecture and works on each card alone and on a layer split. So the mix of gfx1100 and gfx1201 under a
tensor split looks like the most likely trigger; I can't confirm it without two identical cards. The build/runtime
mismatch above (built with 7.2.4, running on 10.1 libraries) is the other difference from your box, and I can rerun on a pure 7.2.4
runtime if that helps rule it out.

## Window speeds on a slower link

Additionally, you may be interested in some KV streaming speeds from a less optimal setup. Your notes measure about
56 GB/s host-to-card on your R9700s, whereas here the 9070 gets about 28 GB/s (PCIe 4.0 x16) and the 7900 GRE about
3.25 GB/s, since it sits behind the chipset on PCIe 3.0 x4. Especially with the chipset link, the drop-off past the
window is quite noticeable, so in case it is useful for the docs or for `--fit`'s advice, here is what I measured.

**Two cards, stock r279**, default settings (no tuning variables), q8_0/q8_0, `-dev ROCm1,ROCm0 -sm tensor -c 204800 -b 4096
-ub 1024`, MTP (`--spec-type draft-mtp-adaptive,ngram-mod --spec-draft-n-max 7`), `--cache-ram 0` in both arms, so
the only difference is `--kv-window 32768`:

| | No window | `--kv-window 32768` |
|---|---:|---:|
| VRAM after load, GRE / 9070 | 14,444 / 13,763 MiB | 11,550 / 10,795 MiB |
| prompt 10,930 tokens (inside the window) | 456 t/s | 457 t/s |
| prompt 62,564 tokens (about 30k cells past the window) | 403 t/s | 382 t/s (−5 %) |
| decode after that prompt, 48 tokens | 52.6 t/s | **0.40 t/s** (116 s) |
| MTP draft acceptance in that request | 0.55 | 0.49 |

**Each card alone** (stock r279, default settings, Qwen3.8-27B UD-IQ4_XS, `-c 65536 --kv-window 8192`, q8_0/q8_0,
no MTP, `--cache-ram 0`; 32 tokens of decode after each prompt):

| | RX 9070 alone (PCIe 4.0 x16) | RX 7900 GRE alone (PCIe 3.0 x4, chipset) |
|---|---:|---:|
| prompt 10,779 tokens (about 2,600 cells spilled) | 1,008 t/s | 336 t/s |
| decode after it | 32.9 t/s | 29.2 t/s |
| prompt 62,413 tokens (about 54,000 cells spilled) | 760 t/s | 247 t/s |
| decode after it | **10.6 t/s** | **0.24 t/s** |

The 9070 lands about where your cost model puts it: about 1.8 GB of spilled KV per step at 28 GB/s is roughly 65 ms
on top of a normal step. The GRE is far below its own link: its host-to-card copies measure 3.25 GB/s, but 1.8 GB
per step at 0.24 t/s is under 0.5 GB/s. I don't know whether that is the chipset path or how gfx1100 reads pinned
host memory in place. On the tensor split every step waits for the GRE, which would explain the 0.4–0.6 t/s there.

Logs and scripts are on hand if you want any of them.

## Discussion

<div class="orion-stack">
<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">KA</span> <b>@kapitalmouse</b> <span class="orion-quiet">· 2026-11-14</span></p>

chiming in that i have also encountered this same issue when experimenting with kv-window -- it looked like a fantastic feature to support a ~160k f16 kv but spill over to dram before compaction. it simply didn't load. i have a bifurcated PCIe5 x8 motherboard, but one of my devices is PCIe4 only.

using the suggested settings into llama bench before realizing that LLAMA_ARG_KV_WINDOW isn't registered with llama-bench; with LLAMA_KV_RESIDENT_CELLS=8196 i get a crash with a similar log as noted in the earlier issue: 

```
ROCm error: invalid argument
  current device: 1, in function ggml_backend_cuda_buffer_get_tensor_2d ggml-cuda.cu:2277
  hipMemcpy2DAsync(pin, size, (const char *) tensor->data + offset + e0 * stride_tensor, stride_tensor, size, n, hipMemcpyDeviceToHost, ((hipStream_t)2)) ggml-cuda.cu:143: ROCm error
```

As a work around, i have a 20 kB, ~3k word file i told to summarize, setting `-n 2048` so that different generated response lengths don't bias the speed report much.

VRAM only: 

GGML_CUDA_ALLREDUCE=hybrid ./llama-cli -hf ukisai/Swift-1.5-Qwen3.8-27B-GGUF:Q5_K_M -ngl 999 -b 8192 -ub 2048 -ts 24,16 -sm tensor -dev ROCm1,ROCm0 -st -c 65536 -n 2048
```
[ Prompt: 1400.2 t/s \| Generation: 46.2 t/s ]
```
using `LLAMA_ARG_KV_WINDOW=8192` otherwise same command
```
[ Prompt: 1199.3 t/s \| Generation: 31.4 t/s ]
```
using `LLAMA_ARG_KV_WINDOW=1` to test catastrophic DRAM-only decode conditions, otherwise same command
```
[ Prompt: 407.2 t/s \| Generation: 18.5 t/s ]
```
Without bench working i can't give the most precise perf examples, but i see roughly a worse-case of 70% penalty when not having to route thru the chipset.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-14</span></p>

Thank you for the feed-back @mjohanning99 and @kapitalmouse 

Working on this right now

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-14</span></p>

Thanks both, and especially for the two detailed reports. r286 fixes this.

## The crash

Your stack named the path exactly: `ggml_backend_cuda_kv_region_get_tensor_2d` then
`ggml_backend_cuda_buffer_get_tensor_2d`, i.e. the **buffer interface**, the synchronous direction. r204 had
converted the windowed KV region's 2-D state copies to 1-D, but only on the **async** side; the two sync
directions still issued `hipMemcpy2DAsync` against the region's VA, which mixes device memory and host memory
inside one reservation. Some drivers refuse a 2-D copy on that VA, and yours is one of them.

The reason you reached the sync path at all is the batched save's 256 MiB cap: a 27B slot at ~10.8k tokens is
around 670 MiB of state (I measured 324 MiB at 5246 tokens), so `flush_async` declines and the destructor falls
back to the per-tensor sync copy. That is also why `LLAMA_STATE_ASYNC=0` changed nothing for you.

So a region-backed buffer's 2-D directions are now 1-D only, in both interfaces: the row block is gathered or
scattered on the device (a new `ggml_cuda_cpy_2d_rows`, 16-byte units, row from the grid) and crosses the link
as one contiguous copy per chunk. The delivery no longer depends on the driver accepting a 2-D copy on a
region-backed VA at all, which is the same rule already recorded for the movable-boundary slab.

Note for reproducing on other hardware: on my gfx1201 boxes (ROCm 10.1.0 and 7.14.1) the 2-D copy is accepted,
so it does not abort here. I could only force the path with `LLAMA_STATE_ASYNC_MAX_MIB=1` plus a window. Your
mixed gfx1100 + gfx1201 pair is what exposed it.

## A much bigger problem the same loop was hiding

The async fallback r204 added did one synchronous copy **per row**, and a split splice's row is 544 bytes. On a
windowed 2-GPU split that made a slot save plus reload take **4686 ms** instead of the synchronous path's 41 ms,
191x, on the server's default in-RAM prompt cache (`--cache-ram`). It is now **24.5 ms**, and the batched path is
faster than the synchronous one again, as intended. The state gate now fails if the batched save+load ever
exceeds 3x the synchronous arm, so this cannot come back silently.

## Your llama-bench report, kapitalmouse

You were right. `--kv-window` and `--kv-attendance-pool` were registered only for server, perplexity and CLI, so
the common parser never added them to llama-bench, llama-batched-bench or llama-parallel, and neither did their
`LLAMA_ARG_*` env forms. They are normal common options now, and llama-bench (which has its own argument parser)
takes `--kv-window <auto|N>` properly and prints it as a column.

## About the decode numbers, and what a window actually costs

mjohanning99's aside was worth chasing, and the honest answer changed two things in the delivery.

The spill is never copied: the attention kernel reads the host mapping in place. I measured that read path
directly on gfx1201: 27.9 GB/s for a `hipHostMalloc` mapping and 29.0 GB/s for the `cuMemCreate(HOST)` mapping a
spill actually uses, so it runs at roughly link speed, because a spilled tensor's leading cells are one
contiguous run. The decode curve agrees: one extra 4 MiB spill unit per tensor costs 4.6 ms of a 60 ms step at a
31k request, i.e. 15 to 30 GB/s.

So the per-token cost is `spilled bytes / your read rate`, and it is linear in how far a request outgrows the
window. Measured on one R9700, 27B, q8_0 KV, 32 greedy tokens:

| request | window | decode |
|---|---|---|
| 5246 tokens | off, 2048, 4096 | 30.5 t/s (spill below one map unit: free) |
| 5246 tokens | 512 or 1 | 27.3 t/s (-10%) |
| 10492 tokens | off / 4096 / 2048 | 30.0 / 27.0 / 24.3 t/s (-10% / -19%) |
| 31000 tokens | off / 8192 / 4096 | 29.0 / 16.8 / 15.6 t/s (-42% / -46%) |

Two consequences for your boxes. The spill is quantised to a whole 4 MiB map unit per tensor, which is why a
shallow window costs nothing at all and a deep one costs a lot, abruptly. And the rate is a property of your
card's host aperture, not of the link's spec sheet: your GRE behind the chipset reads its spill at under 1 GB/s
against 3.25 GB/s of DMA, which is what turns a 30k cell spill into 0.24 t/s. That is real physics for this
feature, not a bug: at those depths the alternative to a spilled KV is an OOM.

What I changed is that the model no longer assumes the link rate. The window's startup line and `--fit`'s
per-token estimate now divide by a per-device calibration of the in-place read path, so on your pair the numbers
you get are your pair's, and the startup line states the read time at full spill before you start generating.
`--kv-window auto` and `--fit` are worth reading before committing to a deep window on that machine.

I also added a consumer section to the README with the table above, since you suggested giving people on slower
links something to compare against.

Measurements, including the two measurement traps I fell into on the way (the region debug knob makes any
spilling timing meaningless, and a strided probe is not the shape a spill has), are in
`benchmarks/2026-11-14-kv-window-313.md`.

Please give r286 a run on your pair when you get a chance: the abort should be gone with the window at 32768,
your existing flags unchanged. If the deep-decode cost is still worse than the model predicts for your GRE,
send me the `WINDOWED KV ENABLED` line and I will look at the aperture read rate on that card specifically.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-14</span></p>

One follow-up for @kapitalmouse, since your numbers are the one data point our model does not explain.

Your arm was `LLAMA_ARG_KV_WINDOW=8192` with roughly a 5k token prompt and `-n 2048`, and you measured 31.4 t/s
against 46.2 t/s. With a window that is deeper than the request, nothing is supposed to spill at all: the spill
is quantised to a whole 4 MiB map unit per tensor, which at this shape is ~3.6k cells, so a window at 8192 with
~5k used cells spills zero and costs zero. On my box that arm reads exactly the same as no window.

So if you still have the log, the two lines that would settle it are:

    WINDOWED KV ENABLED: the newest ...        (it reports the spill at full context and the measured read rate)
    common_params_fit_impl: the KV cache is ... (the window it actually took)

If that first line says a window of 8192 and your prompt really was under ~4.6k tokens (8192 minus one map unit),
then something else cost you that 32% and I would like to see it. If the prompt was deeper than that, the number
is the depth effect from the table above and it is behaving as designed.

Same offer to @mjohanning99: the `WINDOWED KV ENABLED` line and the `in-place host read ... measures` line from
your pair would tell me whether the GRE's aperture read rate is what I expect, and whether the model's prediction
matches your measured decode.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">KA</span> <b>@kapitalmouse</b> <span class="orion-quiet">· 2026-11-14</span></p>

i was a little bit confused as well, because my personal model did lead to it not spilling (the reason i tried tok=1). the operator seems to suggest 5996 reading tokens, so the +2024 output limit would land just short of pushing the 8192 spill. good read.

## retest

on the same version as before... (git commit hash ed10e2c4, i wanna say r283)
**Single Device only**

### -dev ROCm1 only (PCIE v4 x8)
```
0.15.897.699 W llama_kv_cache: WINDOWED KV ENABLED: the newest 8192 of up to 65536 cells stay in VRAM, everything older spills to pinned system RAM (2.0 KiB per cell).  The spill grows with the used extent, up to 3584.00 MiB at full context, and every spilled cell is read over the PCIe link per step (14 GB/s, calibrated).  Unset LLAMA_KV_RESIDENT_CELLS or LLAMA_KV_REGION to keep the KV fully resident.
```

## on r286

with your updated logging:

### -dev ROCm1 (RDNA3, 7900 XTX)

0.01.787.101 I ggml_backend_cuda_kv_region_spill_ram_budget: windowed KV spill ceiling: 85% of MemAvailable = 50213.3 MiB (LLAMA_KV_SPILL_RAM_PCT)
/0.01.841.796 I ggml_cuda_kv_region_spill_read_gbps: device 1: in-place host read (a spilled KV cell) measures 9.69 GB/s over 128.0 MiB
0.01.841.801 W common_params_fit_impl: the KV cache is WINDOWED: 8192 of 65536 cells resident (512.0 MiB of 4096.0 MiB), 3584.0 MiB spilled to pinned system RAM
0.01.841.806 W common_params_fit_impl:   -> it costs 3584.0 MiB less VRAM (20368.3 MiB projected vs a 1024 MiB target, 4007.7 MiB free); the spill reads 64.0 KiB per cell over the link (10 GB/s, calibrated) on every step, so a token at the full context reads 3584.0 MiB = about 387.9 ms at that rate, and nothing spills below depth 8192

### -dev ROCm0 (RDNA4, 9070 XT) using a smaller model since i can't run Q27B on it (16 GB VRAM)

0.01.572.294 I ggml_cuda_kv_region_spill_read_gbps: device 0: in-place host read (a spilled KV cell) measures 13.20 GB/s over 128.0 MiB
0.01.572.300 W common_params_fit_impl: the KV cache is WINDOWED: 8192 of 10000 cells resident (185.5 MiB of 226.4 MiB), 40.9 MiB spilled to pinned system RAM
0.01.572.306 W common_params_fit_impl:   -> it costs 40.9 MiB less VRAM (3077.3 MiB projected vs a 1024 MiB target, 13014.7 MiB free); the spill reads 23.2 KiB per cell over the link (13 GB/s, calibrated) on every step, so a token at the full context reads 40.9 MiB = about 3.3 ms at that rate, and nothing spills below depth 8192
0.01.572.307 I common_fit_params: successfully fit params to free device memory

### -devROCm1,ROCm0, VRAM offload only

i didn't see the specific byline on multiple devices that you were looking for even with -lz 4 with full vram offload. note i didn't run with -cram 0 if that's a problem. There's a substantial decode regression compared to my previous test because i am experimenting with my cxx compiler settings (and these are apparently very bad ones).

[ Prompt: 1177.4 t/s | Generation: 26.8 t/s ]

### -devROCm1,ROCm0, 8k window

Approx 30% degradation

[ Prompt: 913.8 t/s | Generation: 19.1 t/s ]
```
0.01.681.034 W common_params_fit_impl: the windowed KV needs one region-backed KV cache to size against (this config has 2 device(s)); the window is left as configured
0.01.681.040 I common_params_fit_impl: projected memory use with initial parameters [MiB]:
0.01.681.041 I common_params_fit_impl:   - ROCm1 (AMD Radeon RX 7900 XTX (gfx1100)):  24560 total,  16066 used,   8309 free vs. target of   1024
0.01.681.042 I common_params_fit_impl:   - ROCm0 (AMD Radeon RX 9070 XT (gfx1201)) :  16304 total,  10886 used,   5205 free vs. target of   2181
0.01.681.042 I common_params_fit_impl: projected to use 26952 MiB of device memory vs. 40468 MiB of free device memory
0.01.681.042 I common_params_fit_impl: targets for free memory can be met on all devices, no changes needed
0.16.044.540 W llama_kv_cache: WINDOWED KV ENABLED: the newest 8192 of up to 65536 cells stay in VRAM, everything older spills to pinned system RAM (2.0 KiB per cell).  The spill grows with the used extent, up to 3584.00 MiB at full context, and every spilled cell is read IN PLACE over the PCIe link on every step (9.51 GB/s in place, calibrated, the measured in-place read rate), so a token at the full context reads 3584.0 MiB in about 367.9 ms -- and that is linear in how far a request outgrows the window, so judge W against the depth you actually run; a card that reads its host aperture below its DMA link scales it up from there.    Unset LLAMA_KV_RESIDENT_CELLS or LLAMA_KV_REGION to keep the KV fully resident.

0.45.406.528 I slot launch_slot_: id  0 | task 0 | processing task, is_child = 0
0.45.406.554 I slot   operator(): id  0 | task 0 | new prompt, n_ctx_slot = 65536, n_keep = 0, task.n_tokens = 5996
0.45.406.574 I slot   operator(): id  0 | task 0 | cached n_tokens = 0, memory_seq_rm [0, end)
0.45.553.386 I ggml_cuda_op_gated_delta_net_impl: chunked GDN prefill n=42 K=1 n_seqs=1 (chunked 26 + sequential tail 16, snapshots written; rollback bound n_rs_batch=0 is NOT a selection input, see the note above; GGML_CUDA_GDN_TAIL=0 restores whole-batch chunking)
0.45.663.084 I slot   operator(): id  0 | task 0 | cached n_tokens = 42, memory_seq_rm [42, end)
0.45.740.042 I slot create_check: id  0 | task 0 | created context checkpoint 1 of 32 (pos_min = 41, pos_max = 41, n_tokens = 42, size = 149.626 MiB)
0.45.742.676 I sched_graph_realloc: graph reallocation: nodes = 3889 (changed = 0), splits = 3, n_same = 2, n_diff = 0
0.47.091.570 I sched_graph_realloc: graph reallocation: nodes = 3889 (changed = 0), splits = 3, n_same = 3, n_diff = 0
0.48.797.147 I slot print_timing: id  0 | task 0 | prompt processing, n_tokens =   3944, progress = 0.66, t =   3.39 s / 1163.23 tokens per second
0.48.797.149 I slot   operator(): id  0 | task 0 | cached n_tokens = 3944, memory_seq_rm [3944, end)
0.49.301.204 I slot create_check: id  0 | task 0 | created context checkpoint 2 of 32 (pos_min = 3943, pos_max = 3943, n_tokens = 3944, size = 149.626 MiB)
0.49.303.222 I sched_graph_realloc: graph reallocation: nodes = 3889 (changed = 0), splits = 3, n_same = 4, n_diff = 0
0.51.305.305 I slot print_timing: id  0 | task 0 | prompt processing, n_tokens =   5992, progress = 1.00, t =   5.90 s / 1015.81 tokens per second
0.51.305.307 I slot   operator(): id  0 | task 0 | cached n_tokens = 5992, memory_seq_rm [5992, end)
0.51.305.647 I slot init_sampler: id  0 | task 0 | init sampler, took 0.33 ms, tokens: text = 5996, total = 5996
0.51.862.503 I slot create_check: id  0 | task 0 | created context checkpoint 3 of 32 (pos_min = 5991, pos_max = 5991, n_tokens = 5992, size = 149.626 MiB)
0.51.969.034 I sched_graph_realloc: graph reallocation: nodes = 3881 (changed = 0), splits = 3, n_same = 5, n_diff = 0
```

### two devices. only window=1

(roughly 70% degradation)

[ Prompt: 294.2 t/s | Generation: 10.3 t/s ]

0.01.672.219 W common_params_fit_impl: the windowed KV needs one region-backed KV cache to size against (this config has 2 device(s)); the window is left as configured
0.01.672.224 I common_params_fit_impl: projected memory use with initial parameters [MiB]:
0.01.672.225 I common_params_fit_impl:   - ROCm1 (AMD Radeon RX 7900 XTX (gfx1100)):  24560 total,  16066 used,   8309 free vs. target of   1024
0.01.672.225 I common_params_fit_impl:   - ROCm0 (AMD Radeon RX 9070 XT (gfx1201)) :  16304 total,  10886 used,   5205 free vs. target of   2181
0.01.672.225 I common_params_fit_impl: projected to use 26952 MiB of device memory vs. 40468 MiB of free device memory
0.01.672.225 I common_params_fit_impl: targets for free memory can be met on all devices, no changes needed
0.01.672.226 I common_fit_params: successfully fit params to free device memory
0.01.672.228 I common_fit_params: fitting params to free memory took 0.19 seconds
0.16.259.221 W llama_kv_cache: WINDOWED KV ENABLED: the newest 1 of up to 65536 cells stay in VRAM, everything older spills to pinned system RAM (2.0 KiB per cell).  The spill grows with the used extent, up to 4095.94 MiB at full context, and every spilled cell is read IN PLACE over the PCIe link on every step (9.52 GB/s in place, calibrated, the measured in-place read rate), so a token at the full context reads 4095.9 MiB in about 420.1 ms -- and that is linear in how far a request outgrows the window, so judge W against the depth you actually run; a card that reads its host aperture below its DMA link scales it up from there.    Unset LLAMA_KV_RESIDENT_CELLS or LLAMA_KV_REGION to keep the KV fully resident.

### BENCH

confirmed the settings are working so i pulled your changes, unfortunately, i fault:

GGML_CUDA_ALLREDUCE=hybrid ./llama-bench -hf ukisai/Swift-1.5-Qwen3.8-27B-GGUF:Q5_K_M -ngl 999 -b 8192 -ub 2048 -ts 24/16 -sm tensor -dev ROCm1/ROCm0 -d 0,8096,16384,65536 -p 4096 -n 64 --kv-window auto,8192

```
| model                          |       size |     params | backend    | ngl | n_batch | n_ubatch |     sm | dev          | ts           |  kv_window |            test |                  t/s |
| ------------------------------ | ---------: | ---------: | ---------- | --: | ------: | -------: | -----: | ------------ | ------------ | ---------: | --------------: | -------------------: |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 |          pp4096 |       1463.37 ± 3.53 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 |            tg64 |         47.20 ± 0.26 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 |  pp4096 @ d8096 |       1339.74 ± 2.95 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 |    tg64 @ d8096 |         46.11 ± 0.35 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 | pp4096 @ d16384 |       1236.55 ± 1.98 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 |   tg64 @ d16384 |         45.10 ± 0.34 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 | pp4096 @ d65536 |        844.94 ± 1.66 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |         -1 |   tg64 @ d65536 |         40.04 ± 0.26 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |          pp4096 |       1460.31 ± 0.65 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |            tg64 |         47.13 ± 0.19 |
Warning: Queue error - HSA_STATUS_ERROR_MEMORY_FAULT

****************************************************************************
*** GPU HANG ANALYSIS - VGPU(0x3d439020) Queue(0x7f665a126000)
****************************************************************************
SWq=0x7f665a126000, HWq=0x7f6307600000, id=8, priority=1, Dispatch Header = 0xd02 (type=2, barrier=1, acquire=2, release=1), setup=3, grid=[256, 2048, 1], workgroup=[256, 1, 1], private_seg_size=0, group_seg_size=128, kernel_obj=0x7f611ea6c980, kernarg_address=0x7f62ca81a600, completion_signal=0x0, rptr=2397026, wptr=2397079
****************************************************************************

:0:rocdevice.cpp            :3948: 19827231760 us:  [host: three-keels, GPU index: 0, faulting addr: 0x7f62d7200000, kernel: void rms_norm_mul_rope_f32<256, false, __half, 0, 0, false>(float const*, __half*, int, int, int, long, long, long, long, long, long, float, float const*, long, long, long, HIP_vector_type<unsigned int, 3u>, HIP_vector_type<unsigned int, 3u>, HIP_vector_type<unsigned int, 3u>, HIP_vector_type<unsigned int, 3u>, int, int const*, float, float, float, rope_corr_dims, float, float const*, long const*, int, bool, float, rope_kv_cache, mrope_sections, int)]
Memory access fault by GPU node-1 (Agent handle: 0x2ee49ab0) on address 0x7f62d7200000. Reason: Page not present or supervisor privilege.
Failed to write segment data: Invalid argument
GPU coredump: handler exited with error (status: 1)
```

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">KA</span> <b>@kapitalmouse</b> <span class="orion-quiet">· 2026-11-14</span></p>

follow up: fault is delayed when doing ctk q8_0 ctv q8_0

GGML_CUDA_ALLREDUCE=hybrid ./llama-bench -hf ukisai/Swift-1.5-Qwen3.8-27B-GGUF:Q5_K_M -ngl 999 -b 8192 -ub 2048 -ts 24/16 -sm tensor -dev ROCm1/ROCm0 -d 0,8096,16384,65536 -p 4096 -n 64 --kv-window 8192 -ctk q8_0 -ctv q8_0

ggml_cuda_init: found 2 ROCm devices (Total VRAM: 40864 MiB):
  Device 0: AMD Radeon RX 9070 XT, gfx1201 (0x1201), VMM: yes, Wave Size: 32, VRAM: 16304 MiB
  Device 1: AMD Radeon RX 7900 XTX, gfx1100 (0x1100), VMM: yes, Wave Size: 32, VRAM: 24560 MiB

| model                          |       size |     params | backend    | ngl | n_batch | n_ubatch | type_k | type_v |     sm | dev          | ts           |  kv_window |            test |                  t/s |
| ------------------------------ | ---------: | ---------: | ---------- | --: | ------: | -------: | -----: | -----: | -----: | ------------ | ------------ | ---------: | --------------: | -------------------: |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 |   q8_0 |   q8_0 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |          pp4096 |       1470.10 ± 2.89 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 |   q8_0 |   q8_0 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |            tg64 |         46.41 ± 0.24 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 |   q8_0 |   q8_0 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |  pp4096 @ d8096 |     1234.79 ± 237.59 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 |   q8_0 |   q8_0 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |    tg64 @ d8096 |         45.76 ± 0.38 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 |   q8_0 |   q8_0 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 | pp4096 @ d16384 |       1226.58 ± 2.14 |
| qwen35 27B Q5_K - Medium       |  19.48 GiB |    27.32 B | ROCm       | 999 |    8192 |     2048 |   q8_0 |   q8_0 | tensor | ROCm1/ROCm0  | 24.00/16.00  |       8192 |   tg64 @ d16384 |          8.94 ± 2.64 |

ggml_backend_cuda_kv_region_log: device 0: host growth refused (region 868 MiB, mapped 734 MiB, wanted 864..868 MiB, cap 0 MiB). A kernel read or write above the mapped extent FAULTS THE GPU instead of returning an error, so the batch is refused instead.  Lower -c, raise LLAMA_KV_REGION_MAP_MAX_MIB, or unset LLAMA_KV_REGION to keep the whole KV resident.

llama-kv-cache.cpp:2790: grow_regions: the KV region/mirror cannot be grown to 49152 cells and a batch that needs more than the mapped extent would fault the GPU.  Lower -c, raise LLAMA_KV_REGION_MAP_MAX_MIB or LLAMA_KV_SPILL_RAM_PCT, or `--kv-attendance-pool off` / `--kv-region 0`.

</div>

<div class="orion-card contrib-comment" markdown="1">
<p class="contrib-head"><span class="contrib-avatar">ST</span> <b>@stew675</b> <span class="orion-quiet">· 2026-11-14</span></p>

@kapitalmouse I created a new issue https://github.com/stew675/llama-cpp-rdna-boosts/issues/314 on your behalf to track fixes based upon your excellent feedback.

I'll start work on it as soon as this current re-org task is done

</div>

</div>

My part is the report and diagnosis in the issue above; the delivery commit above carries the fix.

