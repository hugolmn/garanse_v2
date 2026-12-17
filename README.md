# Garanse v2 — squelette

Refonte statique de [garanse.github.io](https://garanse.github.io), en
coexistence avec la v1 sous **`/v2`** pendant le développement.

> État au 17/12/2026 : squelette prêt pour le premier push. Ce repo ne
> contient que templates/CSS/JS/scripts (+ 6 posts d'exemple pour le
> build local) ; le contenu réel est récupéré au build depuis
> `hugolmn/garanse` (voir « Contenu réel »). Patch Azure préservant
> `v2/` déjà poussé sur la v1 (commit `610bea27`).

## Architecture

| | v1 (actuelle) | v2 (ce repo) |
|---|---|---|
| Source | `hugolmn/garanse` (Jekyll, thème Barber) | `hugolmn/garanse_v2` (Jekyll, ce squelette) |
| Build | Azure Pipelines (recommit dans la source) | GitHub Actions (`.github/workflows/deploy.yml`), aucun commit retour |
| Sortie | racine de `Garanse/garanse.github.io` | sous-dossier **`v2/`** du même repo, `baseurl: /v2`, **noindex** |
| Workflow artiste | pull → post + image → push sur `garanse` | inchangé pendant la coexistence : la v2 relit le contenu v1 à chaque build (push v2, manuel, ou quotidien 05:17 UTC) |

Décisions appliquées (arbitrages du 17/12/2026, prioritaires sur les specs
d'origine) : un seul `artworks.json` minifié chargé paresseusement ;
**prix absent/nul = vendue** ; schéma d'URLs d'images actuel conservé
(`/assets/images/<taille>/<IMAGE>.jpg`, tailles 240/360/480/720/1080) ;
**fond blanc uniquement** ; menu 5 entrées (Galerie, Ateliers, Expos,
À propos, Contact) ; **aucune notion de Série** (pas de filtre, pas de
lien Garanse & Fanchon) ; filtres Disponibilité / Couleur / Format / Prix.

### Versions visuelles sous /v2

Plusieurs directions coexistent via un sélecteur discret (phase de
relecture, retiré au cutover) : `?direction=N`, choix mémorisé
(`localStorage`). Numéros stables :

- **1** White Cube · **9** Éditoriale asymétrique · **11** Frise ·
  **12** Cartels de musée · **14** Mosaïque aérée

Contraintes design : angles droits sur les images carrées/rectangulaires
(seule une toile ronde, ex. « Rond diamètre 40 », s'affiche en cercle) ;
aucun numéro associé aux toiles ; aucune barre/cadre/filet autour des
toiles ou textes **sauf direction 12** (cadre fin + passe-partout,
circulaire pour la ronde, cartel) ; grille jamais trop dense.

### Données

Les posts gardent leur schéma YAML historique, jamais renommé :
`title` (citation), `title_author`, `date`, `technique`,
`dimensions` (`70x100` ou `Rond diamètre 40`), `price` (absent = vendue),
`image`, `author`, `tags` (couleurs). Clés optionnelles acceptées :
`statut` (`disponible|reservee|vendue`, prime sur le prix),
`detail_image`, `titre`.

`_plugins/artworks_json.rb` génère `/assets/data/artworks.json` au build :
dimensions parsées (orientation dont Rond, tranches de format/prix),
statut dérivé, couleurs depuis les tags (les tags non-couleur ne sont pas
une facette), URLs d'images par taille, dimensions pixels réelles,
texte de recherche normalisé sans accents.

## Builder en local

Prérequis : Ruby ≥ 3.1, Bundler, Python 3 + Pillow.

```bash
bundle install
python3 scripts/make_sample_images.py   # placeholders d'exemple (une fois)
bundle exec jekyll build
python3 scripts/generate_images.py --dest _site/assets/images
# Servir _site sous /v2 pour tester comme en production, par ex. :
python3 -m http.server 4000 --directory _site   # puis / (baseurl /v2 dans les liens)
```

Pour un aperçu local sans le préfixe `/v2`, builder avec
`bundle exec jekyll build --baseurl ""` (ne pas committer ce réglage).

## Contenu réel (synchronisé au build)

Vérifié le 17/12/2026 sur `hugolmn/garanse` (lecture seule) : **530
posts** (2017-2026), 304 vendues (prix absent), 225 disponibles
(120-9 999 €, médiane 750 €), tags = 11 couleurs (Bleu, Jaune, Orange,
Vert, Rouge, Rose, Marron, Gris, Violet, Blanc, Noir ; variantes
minuscules normalisées) + thème « Marines » (50 posts, cherchable, pas
une facette couleur), ~40 toiles rondes (`Diam 50`, `O50`, `O60`,
`Rond diamètre 40`…) + 1 ovale, formats `40x40 3D`, `3x30x60` parsés.
Pages Ateliers (55 € solo / 50 € duo confirmés), À propos et Contact :
contenu réel repris dans le squelette. Expos : planning annuel
`expos/2022-2026.md` + 4 expositions 2020 (`_expositions/`).

Le workflow Actions checkout le repo public v1 et lance
`scripts/sync_content.sh _v1 --apply --replace` avant le build :
posts, expositions, images `fullsize/` et fragments expos annuels
remplacent les exemples. Aucun binaire n'est commité dans `garanse_v2`
(le push via le connecteur Muse est texte uniquement) ; les images
placeholder d'exemple ne sont donc pas poussées non plus — le build CI
avec le vrai contenu n'en dépend pas, et en local
`scripts/make_sample_images.py` les régénère.

En local, même synchro depuis un clone v1 :

```bash
./scripts/sync_content.sh /chemin/vers/clone/garanse           # dry-run
./scripts/sync_content.sh /chemin/vers/clone/garanse --apply --replace
```

Reste à décider : iframe carte OpenStreetMap sur Contact (écartée :
zéro service tiers, lien à la place), photo ateliers `DSC_1099`,
affiches `_expositions/`, redirections pages « Par couleur » v1
(vers `/?couleur=<slug>` si on veut les conserver), prix aberrant
9 999 € sur une toile (à confirmer avec l'artiste).

## Prérequis avant premier push / déploiement

1. **Accès Muse au repo** `hugolmn/garanse_v2` : l'ajouter aux repos
   sélectionnés de l'app GitHub, puis vérifier l'écriture.
2. **Secret de déploiement** : créer un token fine-grained limité en
   écriture au seul repo `Garanse/garanse.github.io`, le coller dans
   `garanse_v2` → Settings → Secrets and variables → Actions sous le nom
   **`DEPLOY_TOKEN`**. Jamais dans un chat, jamais dans le code.
3. ~~Patch Azure v1~~ : **fait le 17/12/2026** (commit `610bea27` sur
   `hugolmn/garanse`, `find` excluant `v2/` et les dotfiles). Le test
   témoin se fera au premier déploiement v2 suivi d'un push v1.
4. Premier push du squelette, premier run Actions (le build réussit
   même sans secret ; le déploiement attend `DEPLOY_TOKEN`), contrôle
   de `garanse.github.io/v2/` (noindex présent, v1 intacte).

## Cutover (plus tard)

Quand la direction finale est choisie : retirer le sélecteur
(`_includes/direction-selector.html`, `assets/js/direction.js`, script
inline de `_includes/head.html`, CSS des autres directions), passer
`baseurl: ""` et `noindex: false` dans `_config.yml`, déployer à la
racine du repo de sortie, arrêter le pipeline Azure v1, basculer le
remote de l'artiste sur `garanse_v2` et y déplacer définitivement le
contenu (posts + images). URLs des toiles inchangées
(`/YYYY/MM/DD/<slug>/`).
