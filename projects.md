---
layout: default
title: "marvinjohanning.de — Projects"
description: "Software Marvin Johanning has built or contributed to: Nachtzug, Leiste, ancient-greek.net, Stellwerk and performance work on llama.cpp's RDNA backend."
---

<h1>Projects</h1>

<p>A selection of the bigger things I have built or contributed to. Most of it lives on <a href="https://github.com/mjohanning99">GitHub</a>; my <a href="/cv.html">CV</a> has the short version.</p>

<div class="orion-stack">
	<article class="orion-card">
		<p><b><a href="https://github.com/mjohanning99/nachtzug">Nachtzug</a></b> <span class="orion-quiet">· C++</span> <span class="orion-pill">music software</span></p>
		<p>A beginner-friendly music program for electronic music, such as techno, acid or Berlin School. Every note is in the song’s scale, with an auto drummer, a synthesiser on every track and ideas at the press of a button.</p>
		<p class="orion-row"><a class="orion-key is-small" href="https://nachtzugmusic.com/">Website</a> <a class="orion-key is-small" href="https://github.com/mjohanning99/nachtzug">Source</a></p>
	</article>

	<article class="orion-card">
		<p><b><a href="https://github.com/mjohanning99/leiste">Leiste</a></b> <span class="orion-quiet">· Swift</span> <span class="orion-pill">macOS</span></p>
		<p>A task bar for the Mac: the windows of the desktop you’re on, one click away. The Dock thinks in apps, Leiste thinks in windows — each desktop keeps its own windows, like the task bar in KDE Plasma.</p>
		<p class="orion-row"><a class="orion-key is-small" href="https://github.com/mjohanning99/leiste">Source</a></p>
	</article>

	<article class="orion-card">
		<p><b><a href="https://ancient-greek.net">ancient-greek.net</a></b> <span class="orion-quiet">· PHP</span> <span class="orion-pill">website</span></p>
		<p>A website with information on Ancient Greek, including my books: <i>The Intricacies of Ancient Egyptian Hieroglyphics</i> and my translation of the Apocalypse of John from the original Greek, with the Greek text alongside.</p>
		<p class="orion-row"><a class="orion-key is-small" href="https://ancient-greek.net">Website</a> <a class="orion-key is-small" href="https://github.com/mjohanning99/ancient-greek.net">Source</a></p>
	</article>

	<article class="orion-card">
		<p><b><a href="https://github.com/mjohanning99/stellwerk">Stellwerk</a></b> <span class="orion-quiet">· JavaScript</span> <span class="orion-pill">self-hosted</span></p>
		<p>A self-hosted web UI for the Hermes, Pi and hax coding agents, in your browser and on your phone: streaming output, tool calls, diffs and approvals.</p>
		<p class="orion-row"><a class="orion-key is-small" href="https://github.com/mjohanning99/stellwerk">Source</a></p>
	</article>

	<article class="orion-card">
		<p><b><a href="https://github.com/stew675/llama-cpp-rdna-boosts">llama.cpp RDNA performance work</a></b> <span class="orion-quiet">· HIP/C++</span> <span class="orion-pill">open source</span></p>
		<p>Performance engineering on the RDNA/HIP backend of <code>llama.cpp</code>, contributed to <code>stew675/llama-cpp-rdna-boosts</code> from a dual-GPU test box (RX 7900 GRE behind a PCIe Gen 3 x4 chipset link and an RX 9070). Two performance patches of mine were taken into the release as optional blocks, and I file detailed reports on mixed RDNA3/RDNA4 tensor splits, sampler fast paths and KV cache window handling.</p>
		<p><b>Patches</b></p>
		<nav class="orion-list is-lined" aria-label="Pull requests to rdna-boosts">
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/pull/298"><span>ce-q8-wire: an 8-bit (q8_0) wire for the copy-engine all-reduce</span><span>PR #298 · landed in r259</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/pull/312"><span>mixed-kv: a q8_0 K cache with a smaller V cache, read natively</span><span>PR #312 · landed in r280</span></a>
		</nav>
		<p><b>Patches and reports</b> — the full list with the patch behind every entry, including the per-model <code>env</code> preset in the router config (issue #422, shipped in r431) and the original hybrid all-reduce: <a href="/contributions.html">the contributions page</a>.</p>
		<p><b>Reports and findings</b></p>
		<nav class="orion-list is-lined" aria-label="Issues in rdna-boosts">
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/420"><span>Inkling 2 Mini dual GPU: default layer split puts all weights on the first GPU (3–5× slower)</span><span>#420</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/381"><span>Prefill on a mixed RDNA3 + RDNA4 tensor split (+4.7 % at 32k, +7.2 % at 82k)</span><span>#381</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/374"><span>RDNA3: Q5_K decode has no dense VDR4 path; Q6_K prefill falls back to rocBLAS</span><span>#374</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/373"><span>r353 dropped RDNA3_0 from the verify-band fusion gate, costing gfx1100 1–3 % decode</span><span>#373</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/366"><span>Any presence/repeat penalty disables the exact top-k fast path (−5.7 % MTP decode)</span><span>#366</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/313"><span><code>--kv-window</code> aborts on prompt-cache save under <code>-sm tensor</code></span><span>#313</span></a>
			<a href="https://github.com/stew675/llama-cpp-rdna-boosts/issues/297"><span>MTP draft KV window: image chunk past ~51k context fails with an HTTP 500</span><span>#297</span></a>
		</nav>
	</article>

	<article class="orion-card">
		<p><b>sah and other personal tools</b> <span class="orion-quiet">· various</span> <span class="orion-pill">personal</span></p>
		<p>On top of these there are a large number of smaller personal projects: sah, my own coding agent based on the hax coding agent, a web UI for it, and various other personal tools.</p>
	</article>
</div>

<p class="orion-row">
	<a class="orion-key" href="https://github.com/mjohanning99">More on GitHub</a>
</p>
