---
layout: page
title: Expos
permalink: /expos/
description: "Expositions de Garanse, de la plus récente à la plus ancienne."
---

<!-- Chronologie unique inversée, ancres par année (#2026, #2025, …).
     Les anciennes URLs /expos/YYYY/ redirigent ici (voir expos/*.md).
     Contenu réel synchronisé au build depuis la v1 : planning annuel
     expos/YYYY.md -> _expos_fragments/ (2022-2026 vérifiés le
     17/12/2026) et collection _expositions/ (4 expos de 2020). -->

{% assign fragments = site.expos_fragments | sort: "year" | reverse %}
<nav class="yearnav" aria-label="Expositions par année">
{% for frag in fragments %}<a href="#{{ frag.year }}">{{ frag.year }}</a>{% endfor %}
{% if site.expositions.size > 0 %}<a href="#2020">2020</a>{% endif %}
</nav>
{% for frag in fragments %}
{% if frag.year <= 2023 %}<details class="expo-past"><summary>Expositions {{ frag.year }}</summary>{% endif %}
<section class="expo-year" id="{{ frag.year }}">
{{ frag.content }}
</section>
{% if frag.year <= 2023 %}</details>{% endif %}
{% endfor %}

{% assign expos = site.expositions | sort: "date" | reverse %}
{% if expos.size > 0 %}
<details class="expo-past"><summary>Expositions 2020</summary>
<h2 id="2020">2020</h2>
{% for expo in expos %}
<article class="expo">
  <h3>{{ expo.title }}</h3>
  <p class="meta">{{ expo.date | date: "%d/%m/%Y" }}</p>
  {{ expo.content }}
</article>
{% endfor %}
</details>
{% endif %}
{% if fragments.size == 0 and expos.size == 0 %}
<p>Les prochaines expositions seront annoncées ici.</p>
{% endif %}
