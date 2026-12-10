---
layout: post
title: "Qwen 4 35B finally makes me enjoy using local LLMs"
date: 2026-12-07 12:00:00 +0100
description: "Qwen4-35B-A3B landed on December 4th. After a slow start, it has replaced Qwen 3.8 27B as my daily driver — and it is the first local model whose speeds remind me of a paid API."
---

> - Roughly 1.6× faster than Qwen 3.8 27B at every context depth I measured, with a median of 97 t/s.
> - Quality caught up with, and in places exceeded, the cloud models I use for work.
> - Still three visible quirks: hallucinated screenshots, wrong working directory and rambling thinking.
{: .callout .callout-tldr }

I have been using and messing around with local LLMs for a good while now and [Qwen 3.8 27B](https://huggingface.co/Qwen/Qwen3.8-27B) was the first one that actually wowed me and made me want to learn more about it. However, even after getting a second GPU, speeds were comparatively slow (especially compared to the paid APIs) and it struggled with various things. [Qwen 3.8 Flash Next](https://huggingface.co/Qwen/Qwen3.8-Flash-Next) was a great alternative, but I could only run it using specialised engines and I was not quite as impressed with its quality.

During my using Qwen 3.8 27B, I was very eagerly awaiting the launch of Qwen 4 27B. It was rumoured and teased in November and I woke up every morning, checking [`/r/LocalLLaMA`](https://www.reddit.com/r/LocalLLaMA/) to see whether or not it had finally been released. The general consensus amongst the Redditors whose posts I had been reading was that there was absolutely _not_ going to be another small MoE and that the 27B would be the only small model they'd release.

So it was quite a surprise to everyone when on December 4th (locally for me, anyway) [Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) was released on Hugging Face alongside [Unsloth's quants](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) of it. I had slept rather badly that night and woke up in the morning very excited to finally try it out; and in the evening of that day after support for it (especially in the inference engine that I use) was mostly stable, I tried it out together with my partner.

I was not super impressed at first (to spare you the details and not make this introduction too long) but over the next few days, it very much grew on me and I have been more than happy with it and it has now replaced Qwen 3.8 27B as my daily driver.

## Speeds

<div class="stat-strip">
	<div class="stat"><span class="stat-num">97 t/s</span><span class="stat-label">median generation</span></div>
	<div class="stat"><span class="stat-num">1.6×</span><span class="stat-label">vs. Qwen 3.8 27B</span></div>
	<div class="stat"><span class="stat-num">205k</span><span class="stat-label">context in use</span></div>
	<div class="stat"><span class="stat-num">3.8B</span><span class="stat-label">active params</span></div>
</div>

Qwen 4 35B is the first local LLM that actually gave me speeds that reminded me of those I get through an API (whilst still being usable at the same time. There is no point in using some 2B model that can hardly actually do any of the tasks you would want it to do). Speeds will continue to evolve over time, but here is a table with my current actual speeds collected across all my sessions (at various depths) and compared to Qwen 3.8 27B. These are real-world usage statistics rather than controlled benchmarks using identical workloads.

{: .tbl-cards .tbl-wide }

| Overall                                      | Qwen 3.8 27B | Qwen 4 35B (today) |
| :------------------------------------------- | -----------: | -----------------: |
| Requests                                     |        9,539 |              1,552 |
| Tokens generated                             |        5.43M |              1.36M |
| Median per-request generation speed          |       64 t/s |             97 t/s |
| Typical range, p10–p90                       |    48–82 t/s |         82–115 t/s |
| Median wait before output                    |       0.56 s |             0.35 s |
| 90th-percentile wait                         |        5.3 s |              3.1 s |
| End-to-end throughput (prompt time included) |       48 t/s |             80 t/s |
| Draft tokens accepted                        |          62% |                60% |

<details markdown="1">
<summary>Breakdown by context depth</summary>

{: .tbl-cards .tbl-wide }

| Context depth (tokens) | Requests | Tokens generated | Generation speed (t/s) | Typical range, p10–p90 (t/s) | Prompt reading (t/s) | Median wait before output |
| :--------------------- | -------: | ---------------: | ---------------------: | ---------------------------: | -------------------: | ------------------------: |
| 0–8k                   |       34 |            3,641 |                    107 |                       92–117 |               ~1,770 |                     0.8 s |
| 8–16k                  |       62 |           13,186 |                    113 |                      100–133 |               ~1,860 |                     0.6 s |
| 16–32k                 |       97 |           44,384 |                    108 |                      101–122 |               ~2,060 |                     0.6 s |
| 32–64k                 |      478 |          342,989 |                    106 |                       95–120 |               ~1,870 |                     0.3 s |
| 64–100k                |      363 |          309,277 |                     98 |                       90–108 |               ~1,480 |                     0.3 s |
| 100–150k               |      344 |          413,999 |                     89 |                        81–96 |               ~1,530 |                     0.4 s |
| 150–205k               |      174 |          231,600 |                     85 |                        75–90 |               ~1,450 |                     0.4 s |

</details>

<details markdown="1">
<summary>Per-depth, against Qwen 3.8 27B</summary>

{: .tbl-cards .tbl-wide }

| Context depth (tokens) | Qwen 3.8 27B generation (t/s) | Qwen 4 35B generation (t/s) | Speed-up | Qwen 3.8 prompt reading (t/s) | Qwen 4 prompt reading (t/s) |
| :--------------------- | ----------------------------: | --------------------------: | -------: | ----------------------------: | --------------------------: |
| 0–8k                   |                            72 |                         107 |     1.5× |                        ~1,010 |                      ~1,770 |
| 8–16k                  |                            69 |                         113 |     1.6× |                        ~1,000 |                      ~1,860 |
| 16–32k                 |                            66 |                         108 |     1.6× |                          ~920 |                      ~2,060 |
| 32–64k                 |                            62 |                         106 |     1.7× |                          ~770 |                      ~1,870 |
| 64–100k                |                            56 |                          98 |     1.8× |                          ~600 |                      ~1,480 |
| 100–150k               |                            49 |                          89 |     1.8× |                          ~470 |                      ~1,530 |
| 150–205k               |                            50 |                          85 |     1.7× |                          ~390 |                      ~1,450 |
| All                    |                            59 |                          95 |     1.6× |                          ~860 |                      ~1,710 |

</details>

<div class="chart-row">
{% chart "Generation, t/s" "0–8k,8–16k,16–32k,32–64k,64–100k,100–150k,150–205k" "Qwen 4 35B:107,113,108,106,98,89,85" "Qwen 3.8 27B:72,69,66,62,56,49,50" 40 120 %}
{% chart "Prompt reading, t/s" "0–8k,8–16k,16–32k,32–64k,64–100k,100–150k,150–205k" "Qwen 4 35B:1770,1860,2060,1870,1480,1530,1450" "Qwen 3.8 27B:1010,1000,920,770,600,470,390" 300 2100 %}
</div>

Depending on your particular local setup, this may seem laughable to you. I have seen some rather insane speeds from folk that have FP4-capable GPUs and are using engines such as [Basalt](https://github.com/jesdga95/basalt). But for my very suboptimal setup (with one GPU even behind a chipset PCIe link), these speeds are phenomenal and I have no doubt that they will keep improving. For those using AMD GPUs, the [llama.cpp RDNA boosts repo](https://github.com/stew675/llama-cpp-rdna-boosts) is also worth a look. As of a few hours ago at the time of writing this, Alibaba released [a new MTP head](https://huggingface.co/Qwen/Qwen4-35B-A3B#qwen4-35b-a3b) that they claim increases decoding speeds by about another 15% (for "free", essentially).

> By the by, I would highly recommend you check out the RDNA boosts repo if you have a or several AMD cards, the speed improvements are quite substantial. I have also contributed to the RDNA Boosts repository (you can find my additions [here](/contributions.html)).
{: .callout .callout-info }

I have been using the [`UD-Q4_K_XL` quant](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) and have been quite happy with it. Images do take a bit longer to process as the `UD-Q4_K_XL` with 200k context already fills my cards to the brim. I cannot even do KV offloading to RAM that well because of the rather terrible PCIe link to my 7900 GRE; so pictures are processed by the CPU and take roughly 10 seconds per image. Prompt processing is, obviously, also not nearly at the speed of an API, but roughly twice as fast overall and up to nearly four times as fast at deeper contexts as it was for my Qwen 3.8 27B.

The much less steep speed falloff at depth can, in my opinion, be attributed mostly to their new [QSA (Qwen Sparse Attention) architecture](https://huggingface.co/blog/qwen4) (which was previewed in Flash Next). Unlike Qwen 3.8 27B, it does not have any full attention layers and instead uses a combination of sparse attention and Gated DeltaNet layers. This, therefore, means that its attention work does not grow nearly as much at depth as it does with Qwen 3.8 27B. Whether it is actually able to select the _correct_ tokens to attend to is another matter and I am, at times, a bit worried it may not; but I am not an expert and I trust the folk at Alibaba know what they are doing (though whether inference engines do is another matter).

And speed matters a lot for local inference, at least to me. When your electricity costs €0.35 / kWh, every second that your agent spends running adds to the cost, so making it faster is one of the ways to actually save money (rather than being charged directly for tokens as you would be with an API). Of course, higher speed does not help if it actually takes _longer_ or _just as long_ per task or doesn't even finish your task, so it's very important to look at (at least in my opinion), the time it takes per task. Which leads me to …

# Quality

Overall, after a somewhat rocky start with Qwen 4 35B, I have been absolutely blown away by its capabilities. I had to use Claude for work for smaller things back in April of 2026 and the capabilities of Qwen 4 35B have so far matched if not actually exceeded those of the models I used back then. However, not everything has been quite as I would have hoped it to be and there are still various things about Qwen 4 35B that I hope will continue to improve as time goes on. I remember Qwen 3.8 27B also had a somewhat more rocky launch, so I am hoping things can be ironed out over time.

## The good

I have been doing a lot of experimentation with Qwen 4 35B and today started with the following task: I have this old blog of mine that I would like you to convert. It was a very messy WordPress blog that I had (at some point in the past) badly crawled with `wget`. It had a lot of external resources still linked to it and it was basically impossible to browse. Qwen 4 35B was able to take that, fetch the remaining missing images directly from the (luckily still existing) online source and convert it all into a proper thing using my preferred theme. The first WordPress site of mine took about 30 minutes to convert (which includes several visual verifications on Qwen's part) and this was the result:

{% include figure-pair.html src1="teablog-before.png" alt1="The old WordPress blog with its original dark navigation and post cards" caption1="Before: the old WordPress blog, badly crawled by wget." src2="teablog-after.png" alt2="The converted blog with sidebar, search box and archive banner" caption2="After: rebuilt as a static archive in the current design." %}

I was quite impressed by this because it also implemented a nice search, the tag functionality, the categories and everything. And it did so using my design! I had it write up its own SKILL so that it would be able to do it faster next time and it did so. The next sites I had it convert took about 3-10 minutes each depending on the site and it did so very well! And as someone to whom archiving things is very important, having basically all of my WordPress sites fully converted to my own, fully offline format in under an hour was amazing. The SKILL here helped immensely and I had not really used them much until one of my partners (in one of their own projects) used it and I decided to give it a go. It has been very helpful!

I have been using it also to help me redesign my website a bit faster as well as finally get [ancient-greek.net](https://ancient-greek.net) updated to a slightly more modern theme, fix up a bunch of pages and the navigation and it even helped me uncover a bunch of "hidden" blog posts that never had any links pointing to them so they were, essentially, unreachable. It has been very fun designing with Qwen 4 35B and it reminds me a lot of how I used to design with Claude when I still used that more. It is able to create mockups for me that look pretty good rather quickly and I am able to go in and correct a few things (as I do know CSS decently well by now) and we can continually improve the design. Qwen 3.8 27B was a bit too slow for me in that aspect.

I am overall quite impressed by how well it actually manages to do everything that I have thrown at it and it is the first model where when I use it, I don't end up yearning for Claude or some other API model; and that is simply because it is fast and, for my work, rather capable.

## The bad

But not everything has been great, unfortunately. This is, of course, to be expected. Even frontier models make mistakes all the time and aren't infallible by any stretch of the imagination. Nor do the frontier models get things right on the first try either; even when I used Opus 5.5 or even Fable 5.2, I had to constantly have a back and forth between it and myself. However, there have been a few quirks that I would like to point out. Note that I am using Unsloth's `UD-Q4_K_XL` quant with a `Q8_0` KV cache and `Q8_0` PLE (Per-Layer Embedding)[^1]; your results may vary.

Aside from the below-mentioned outliers, I did, of course, notice various other things that it did badly; I did not, however, want to bring those up that could and frequently do happen with other models. I have used a number of models over the last few months and wanted to point out those things that stuck out to me as particularly "Qwen 4 35B"-ish.

All models have their problems, even the frontier ones. If you just ask a model, "Please make me a cool website with 1,000 features thx and no mistakes!! >:(" and then take the first result you get and roll with it, then you are always bound to get bad results. This may be less relevant for current frontier models, but I do feel as though if you do use it as a tool, it works much better if you actually know at least a little bit about the things that you are doing with it and if you still try to put care into your work and take your time - even if, because they are so fast and capable now, it may be less and less time that you need.

### You're right, I didn't look…

This model, just as its earlier architecture-preview cousin Qwen 3.8 Flash Next, appears to suffer from a strange kind of hallucination for my work: imagining having seen a screenshot. Qwen 4 35B has frequently in my evaluation received a tool call output from a headless browser and then proceeded to totally hallucinate the contents of the screenshots referenced in it; it never actually called the `read` tool to look at those screenshots and simply _thought_ it had. I have observed this exact behaviour in both [Pi](https://github.com/earendil-works/pi) and my own harness. Luckily, I am using my own (private) harness called `sah` which I have been able to edit and improve with that information in mind and it has yet to happen again (I am essentially force-injecting images received back from tool calls now so that it does not have to explicitly request them).

### Wait, where am I…?

Qwen 4 35B has in a few cases forgotten its current working directory and ended up writing to `/root` instead. I am not entirely certain as to why this would happen. I identified a potential issue with my harness (that had _never_ affected any other model I tried in it) which gave the current working directory to the model using `~`, meaning it had to expand the path itself. I am now giving the model the _full_ path `/home/marvin/…` which does finally work. So this could be a harness-related problem, but considering no other model ever had that problem with me, I do feel as though Qwen 4 35B may be particularly sensitive to this.

### Actually… hmm… wait… let me see… and… actually

Qwen 4 35B is typically rather efficient in its thinking and finishes tasks much more quickly than Qwen 3.8 27B did. However, there are certain cases where it simply gets lost. And it is not for lack of knowledge. I have had it consume and use up roughly 400k tokens to finish a task it was supposed to do (for which it had to scan a larger codebase) before I interrupted and asked, "What is your status?". It then immediately replied, "I have all I need, implementing now" and it implemented the feature in 10 minutes.

This, to me, indicates the model seems to struggle a bit with knowing when it has gained enough knowledge and when it can stop thinking. This is a behaviour I observed with the earlier Qwen 3.8 27B releases as well, so I am hopeful that this can be addressed in the future. I am particularly looking forward to the [ukisai Swift 1.5](https://huggingface.co/ukisai/Swift-1.5-Qwen3.8-27b) quants for Qwen 4 35B!

# Conclusion

If you expected Qwen 4 35B to become the next Fable 6 Ultra Plus then you probably were quite disappointed. I am exaggerating a little bit, of course, but from some of the discourse I have seen about it before and after its release, it does, at times, feel as though folk did believe that to be the case.

However, I think what Alibaba has managed to do here is quite impressive to say the least. We have here an MoE model with a mere 3.8B active parameters that beats its dense 27B counterpart from the previous generation in the vast majority of the published launch benchmarks and it even manages to beat or at least come close to Qwen 3.8 Flash Next in a number of them[^2].

I think people sometimes need to take a step back and look at the bigger picture. It is quite obvious at what pace LLMs have advanced in the past few years and even months and it can be easy to forget that Qwen 3.8 27B was released about _four months before Qwen 4 35B_ was. We are seeing improvements in LLMs – not only open-weight but also closed-weight models – happening increasingly fast. It is, I feel, almost a miracle how we are able to have what I personally feel as though is frontier or near-frontier performance from a few months ago locally on our own hardware.

Is it perfect? No. But it doesn't have to be. And we are continually seeing new developments and improvements. [Weight-Space Programming (WSP)](https://arxiv.org/abs/2611.25476) may become a more important technique in the future as well as [looping models](https://mbzuai-oryx.github.io/LoopedWSP/) or looping adapters (essentially reusing some of the model's weights a few times in a loop, lowering decode speed but potentially improving its reasoning capabilities). It feels as though every other week there is a new development.

This is both exciting and quite exhausting and overwhelming at the same time. But we should, in my opinion, see all that through exactly this lens. We are getting essentially free updates (since these open weights are, well, open) at a speed that makes even annual iPhone releases look like an eternity – and unlike those, these improvements are actually improvements and not merely a change in how the cameras are arranged.

[^1]: This is actually one of the really cool parts about Qwen4-35B-A3B. Not only is it an MoE – meaning it only activates around 3.8B of its parameters per token rather than all 35B, hence its computational efficiency –, it also has an additional [20.5B-parameter n-gram embedding table](https://huggingface.co/blog/qwen4). A very high-level way of trying to understand this is basically as a sort of learned "database" that is hooked up to the model to increase its capacity for knowledge. This is not _exactly_ how it works, but it is, I think, an adequate approximation for this blog post's sake. The great part about this embedding table is that it can be [offloaded to SSD with very little impact on inference speed in some setups](https://www.ai-primer.com/engineer/stories/qwen4-ngram-memory-costs). This is exciting for a few reasons: firstly, it means that the model can have a much greater capacity for knowledge without a proportional increase in computational requirements; and secondly, it could (in the future) have implications for keeping the model up to date or (perhaps, though this is all speculation) having the ability to adapt the embedding table to your workflows so that if you mostly work in Ruby, you could have a Ruby-optimised table. There are at the moment various opinions about how well PLE survives quantisation: some quantisation providers seem comfortable using even lower quants, while others (especially [ISTA-DASLab](https://huggingface.co/ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF) at the moment) recommend using BF16, though they also offer Q8_0 as a more storage-efficient alternative. It does not seem as though there is a consensus as of this blog post's publication.

[^2]: It is important to note that Qwen 3.8 27B was still ahead on GPQA (89.2 vs. 86.9) and tied with Qwen 4 35B on Chartography in the [benchmarks published by Alibaba](https://huggingface.co/Qwen/Qwen4-35B-A3B). Qwen 4 35B also still falls behind Qwen 3.8 Flash Next in half of the twelve published benchmarks, most notably on FrontierCode-AA 2.0 (16.1 vs. 27.1), though it rather impressively manages to outperform it on both DeepSWE and NL2Repo.
