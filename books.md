---
layout: default
title: "marvinjohanning.de — Books"
description: "Books and translations by Marvin Johanning, with free e-books hosted here."
permalink: /books/
---

# Books

My own books and translations. The e-books are hosted on this site as
PDFs; longer descriptions, print editions and links to the original
pages live on [ancient-greek.net](https://ancient-greek.net/).

<div class="orion-stack">
{% assign books = site.books | sort: "order" %}
{% for book in books %}
	<article class="orion-card">
		<p><b><a href="{{ book.url }}">{{ book.title }}</a></b> <span class="orion-quiet">({{ book.status }})</span></p>
		<p>{{ book.description }}</p>
	</article>
{% endfor %}
</div>