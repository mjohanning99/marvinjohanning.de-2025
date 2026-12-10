---
layout: post
title: "First impressions of the Qwen 4 35B ThinkingCap quant by BottleCapAI"
date: 2026-12-10 12:00:00 +0100
description: "A day of real work on BottleCapAI's ThinkingCap fine-tune of Qwen 4 35B, measured against the stock model from my agent's session logs: less thinking, flatter thinking at long contexts, slightly slower tokens."
image: /assets/images/notes/reasoning-by-context.png
---

The main issue that I have had with Qwen 4 35B thus far has been its tendency to overthink tremendously on tasks of higher complexity (as I mentioned in my [previous post](/notes/qwen-4-shenanigans.html)); on the one hand, it is, of course, desirable for a model to think more during more difficult tasks, as it would hopefully be more accurate and actually solve tasks better. On the other hand, it can be problematic when the model does not know when to stop thinking and when it actually has all the information it needs.

Qwen 4 35B has been a fantastic model for me in general, but for more difficult tasks, it has, unfortunately, often fallen into the latter category. It would continue to think forever until I stopped it and asked, "What is your status?", upon which it would immediately say that it had all the information it needed and begin implementing.

To me, this always felt as though it was less a lack of intelligence or capability and more a lack of knowledge about when to stop thinking about a certain task and when to begin implementation. I had been hopeful that a fine-tune of Qwen 4 35B would be able to help with this problem, and just yesterday, a promising quant by [BottleCapAI](https://bottlecapai.com/) ([model card and weights on Hugging Face](https://huggingface.co/bottlecapai/ThinkingCap-Qwen4-35B-A3B)) was released that, unlike some others I had seen, actually appeared to be a rather professionally made quant with a (to me) sound methodology. So today, I decided to give it a try.

## The numbers

I am not presenting any apples-to-apples comparisons in this blog post because I am, quite frankly, a bit tired of just running benchmarks all the time instead of trying to actually use my models; so instead, I decided to just use BottleCapAI's quant for a day as I would typically use Qwen 4 35B and then see how their quant compares in terms of intelligence as well as speed.

<div class="stat-strip">
	<div class="stat"><span class="stat-num">&minus;28 %</span><span class="stat-label">thinking per step</span></div>
	<div class="stat"><span class="stat-num">182 &rarr; 115 s</span><span class="stat-label">mean task length</span></div>
	<div class="stat"><span class="stat-num">94 &rarr; 92</span><span class="stat-label">median tok/s</span></div>
</div>

{% include divider.html %}

### How it was measured

Before we begin, I should explain my vocabulary and methodology a bit. This is, of course, not a scientific measurement or comparison (especially since it is not apples to apples), but simply a comparison of my real-world tasks with the base model vs. the fine-tune. This was accomplished by taking the session transcripts from my own harness called `sah` (which includes all the necessary information) and calculating the average amount of thinking used (measured in characters of reasoning text), the average task completion time, the average step completion time and so forth.

To briefly define what I mean when I say either "task" or "step":

- A **task** here is everything that happens between a user message and the model's final reply. Thus, if I tell the model, "Please build me a cool website", and it takes 10 minutes and executes 100 tool calls during that time, and it then comes back to me and says, "Here is your cool website, enjoy!", then this was one task.

- A **step** is what my harness reports as its `turn_usage`. Thus, if the model thinks for 5 minutes during those ten minutes and then does one tool call, that is one step; if, in the following minute, it does 6 tool calls (one every ten seconds), then this would be 6 steps. It is important to note here that a model may actually *batch* tool calls in my harness as well, and if it had done all 6 tool calls mentioned here in *one* batch, it would have been only 1 step.

Thinking time is estimated from the relative character counts of reasoning vs. answer text.

Again, this is absolutely not a very scientific way of going about it, but I felt as though it was a good way for *me* to estimate the behavioural differences between the fine-tune and the base model with some degree of accuracy.

{% include divider.html %}

### How much it thinks

I think the biggest thing that I immediately noticed was that even though it still *did* think quite a lot at times, the amount it thought did not increase with the actual context length as much as it did with the base model.

{% include figure.html src="/assets/images/notes/reasoning-by-context.png"
   alt="Bar chart of mean reasoning characters per step by context size, stock model versus ThinkingCap"
   caption="Mean reasoning per step by context size: the stock model's thinking grows 3.7× from short to long contexts, the fine-tune's grows 1.5×." %}

One thing that sticks out is that in my testing so far, ThinkingCap actually seemed to use *more* reasoning (measured in characters) at smaller context sizes. I am not entirely certain why and, again, it could very well just be my rather unscientific testing here – it does look as though I had a lot of very short and very easy tasks before (just to test the model a bit), which would skew the base model towards lower thinking times in the low-context region.

As you can see, however, ThinkingCap's thinking stays rather level throughout, no matter the context length, whereas the base model tends to go a bit off the rails the longer the conversation goes on. It is definitely something I felt while using it as well!

{% include divider.html %}

### How long tasks take

{% include figure.html src="/assets/images/notes/task-length-summary.png"
   alt="Grouped bar chart of mean, median and 90th percentile task length in seconds, stock model versus ThinkingCap"
   caption="Mean, median and 90th percentile of completed task length." %}

{% include figure.html src="/assets/images/notes/task-length.png"
   alt="Bar chart of the share of completed tasks in each duration bucket, stock model versus ThinkingCap"
   caption="Share of completed tasks by duration: the fine-tune's tail over ten minutes shrinks from 6 % to 1 %." %}

Starting from the means: completed tasks averaged 182 s on the stock model and 115 s on the fine-tune. The median actually moved the other way (43 s to 61 s), so the gain is not in the typical task but in the longer tail! Which is also what the chart shows. There's fewer massive outliers. 

The distribution of completed tasks by duration is a bit more inconclusive, especially because, as I mentioned before, my base-model data does include a fair number of smaller and easier tasks, which is why, I believe, the base model completed more tasks in less than thirty seconds compared to the fine-tune. What I think it does show, however, is that the fine-tuned Qwen does not end up going off the rails quite as much, as you can see in the two rightmost bars of the graph. And (albeit, of course, quite anecdotally) I definitely noticed that it did not end up spinning for ages on tasks that should have been completed much sooner, and it feels like the model does much better at actually *starting* its work once it has gathered enough information (unlike the base model, which often just kept going in my tests, hence the 6 % of tasks needing more than ten minutes to be completed).

{% include divider.html %}

### Where the thinking goes

{% include figure.html src="/assets/images/notes/thinking-by-task-length.png"
   alt="Bar chart of estimated thinking seconds per step by task length bucket"
   caption="Estimated thinking per step by task length." %}

This is also quite apparent when you look at how much each model thinks as the tasks take longer and longer. Both of them exhibit the same behaviour whereby, as the tasks get more complex and take longer, they need to think more between each step. If the tasks ended up being completed within about 30 seconds, both models thought for approximately the same amount of time per step (2.5 s to 3 s); tasks that ended up taking *longer*, however, show quite clearly how the base model ended up needing to think for 15.0 s on average per step vs. 9 s per step for ThinkingCap on ten-to-twenty-minute tasks (and 13.9 s vs. none at all beyond twenty).

{% include divider.html %}

### Slower writing per token

{% include figure.html src="/assets/images/notes/speed-by-context.png"
   alt="Line chart of median generation speed by context size for both models"
   caption="Median generation speed by context size: a few tokens per second slower everywhere." %}

Strangely, on my hardware (two AMD cards running [my llama.cpp build](/tech.html)), the technically smaller quant of ThinkingCap (`Q4_K_M` instead of `Q4_K_XL`) ended up actually decoding more slowly than the bigger [Unsloth Dynamic](https://unsloth.ai/docs/basics/dynamic-3.0-ggufs) one. There could be several reasons for this. Firstly, there was an issue where tensors quantised in a certain way ended up writing much more slowly on my machine even though they were technically smaller ([issue #374 in the RDNA Boosts repo](https://github.com/stew675/llama-cpp-rdna-boosts/issues/374)); secondly, I assume that the unmodified MTP head (and I did try to verify that it was unmodified from the base model) does not guess as well on a fine-tuned model as it does on the base quant. Nevertheless, despite the somewhat slower speeds, both overall task completion and just the overall feeling of using it were much better.

## Intelligence

I don't really want to weigh in on something I did not objectively test with any benchmark here, but in my testing, it did not seem as though it was in any way degraded compared to regular Qwen. There were a few instances where it messed up in a very strange way, but the base quant did so even *more* frequently. I cannot say whether one is more intelligent than the other, but I did not notice any degradation in my work at any rate.

## Conclusion

I have actually been more than happy with this fine tune so far and I feel as though it shows quite clearly that Qwen 4 35B is a very capable model that just needs to be hit on the head with a hammer a bit more so that it stops thinking quite as much. Though perhaps a hammer would be the wrong tool here. 

Of course, all of this is just my mostly subjective experience with this quant that I tried to somewhat verify by comparing it to how my older sessions went. Nevertheless, I have been happier with ThinkingCap than I have with the base quant so far and will continue using it as my daily driver Qwen 4 35B quant for a little bit longer to see if it continues faring this well.

*Note on the numbers:* they cover five days with the stock model against one day with the fine-tune. Once I have a few more days behind me I will update the numbers and charts here.
