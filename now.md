---
layout: default
title: "marvinjohanning.de — Now"
description: "What Marvin Johanning is working on at the moment."
---

# Now

{% assign notes = site.notes | sort: "date" | reverse %}
{% if notes.size == 0 %}
No entry yet.
{% else %}
{% assign latest = notes[0] %}
*Last updated: {{ latest.date | date: "%-d %B %Y" }}.*

{{ latest.content }}

[Read this note in the notes log]({{ latest.url }}).
{% endif %}