---
layout: default
title: "marvinjohanning.de — Notes"
description: "Dated notes and log entries by Marvin Johanning."
permalink: /notes/
---

# Notes

Dated notes about what I am working on, what I learned and what broke.
Every entry also appears in the [feed](/feed.xml).

{% assign notes = site.notes | sort: "date" | reverse %}
{% if notes.size == 0 %}
<p>No entries yet. The newest note will appear here and in the feed.</p>
{% else %}
<div class="orion-stack">
{% for note in notes %}
	<a class="orion-card note-card" href="{{ note.url }}">
		<p class="orion-quiet">{{ note.date | date: "%-d %B %Y" }}</p>
		<p><b>{{ note.title }}</b></p>
		<p class="note-extract">{{ note.excerpt | default: note.content | strip_html | truncatewords: 40 }}</p>
		<p class="more-row">Read more →</p>
	</a>
{% endfor %}
</div>
{% endif %}