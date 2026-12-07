---
layout: post
title: "Qwen 4 35B finally makes me enjoy using local LLMs"
date: 2026-12-07 12:00:00 +0100
excerpt: "Qwen 4 35B A4B landed on December 4th. After a slow start, it has replaced Qwen 3.8 27B as my daily driver — and it is the first local model whose speeds remind me of a paid API."
---

## Preamble

I have been using and messing around with local LLMs for a good while now and Qwen 3.8 27B was the first one that actuall wowed me and made me want to learn more about it. However, even after getting a second GPU, speeds were comparatively slow (especially compared to the paid APIs) and it struggled with various things. Qwen 3.8 Flash Next was a great alternative, but I could only run it using specialised engines and I was not quite as impressed with its quality.

During my using Qwen 3.8 27B, I was very eagerly awaiting the launch of Qwen 4 27B. It was announced and teased in November and I woke up every morning, checking `/r/LocalLLaMA` to see whether or not it had finally been released. The general consensus amongst Redditors was that there was absolutely _not_ going to be another small MoE and that the 27B would be the only small model they'd release.

So it was quite a surprise to everyone when on December 4th (locally for me, anyway) Qwen 4 35B A4B was released on Huggingface alongside Unsloth's quants of it. I had slept rather badly that night and woke up in the morning very excited to finally try it out; and in the evening of that day after support for it (especially in the inference engine that I use) was mostly stable, I tried it out together with my partner.

I was not super impressed at first (to spare you the details and not make this introduction too long) but over the next few days, it very much grew on me and I have been more than happy with it and it has now relaced Qwen 3.8 27B as my daily driver.

## Speeds

Qwen 4 35B is the first local LLM that actually gave me speeds that reminded me of those I get through an API (whilst still being usable at the same time. There is no point in using some 2B model that can hardly actually do any of the tasks you would want it to do). Speeds will continue to evolve over time, but here is a table with my current actual speeds averaged across all my sessions (at various depths).

| Context depth (tokens) | Requests | Tokens generated | Generation speed (t/s) | Typical range, p10–p90 (t/s) | Prompt reading (t/s) | Median wait before output |
|:---|---:|---:|---:|---:|---:|---:|
| 0–8k | 34 | 3,641 | 107 | 92–117 | ~1,770 | 0.8 s |
| 8–16k | 62 | 13,186 | 113 | 100–133 | ~1,860 | 0.6 s |
| 16–32k | 97 | 44,384 | 108 | 101–122 | ~2,060 | 0.6 s |
| 32–64k | 478 | 342,989 | 106 | 95–120 | ~1,870 | 0.3 s |
| 64–100k | 363 | 309,277 | 98 | 90–108 | ~1,480 | 0.3 s |
| 100–150k | 344 | 413,999 | 89 | 81–96 | ~1,530 | 0.4 s |
| 150–205k | 174 | 231,600 | 85 | 75–90 | ~1,450 | 0.4 s |
| All | 1,552 | 1,359,076 | 95 | 82–115 | ~1,710 | 0.35 s |

Depending on your particular local setup, this may seem laughable to you. I have seen some rather insane speeds from folk that have FP4-capable GPUs and are using engines such as Basalt. But for my very suboptimal setup (with one GPU even behind a chipset PCIe link), these speeds are phenomenal.
