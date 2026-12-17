#!/usr/bin/env bash
# Synchronise le contenu réel depuis hugolmn/garanse (v1, lecture seule)
# vers ce squelette v2. Architecture retenue le 17/12/2026 : garanse_v2
# ne contient que templates/CSS/JS/scripts ; le contenu (posts, expos,
# images fullsize) est récupéré au build GitHub Actions depuis le repo
# public v1, pour que l'artiste continue son workflow habituel et que la
# v2 soit toujours à jour. Le contenu ne sera déplacé définitivement
# dans garanse_v2 qu'au cutover.
#
#   ./scripts/sync_content.sh /chemin/vers/clone/garanse            # dry-run
#   ./scripts/sync_content.sh /chemin/vers/clone/garanse --apply    # copie
#   ./scripts/sync_content.sh _v1 --apply --replace                 # CI :
#       remplace aussi les posts/images d'exemple du squelette
#
# Copie : _posts/, _expositions/, assets/images/fullsize/, et transforme
# expos/YYYY.md (planning annuel v1) en fragments _expos_fragments/YYYY.md
# rendus par la page Expos v2. Ne touche ni aux layouts, ni au CSS/JS,
# ni à _config.yml, ni aux pages ateliers/a-propos/contact (contenu réel
# déjà repris dans le squelette le 17/12/2026 ; à resynchroniser à la
# main si l'artiste les modifie).
set -euo pipefail

SRC="${1:?Usage: sync_content.sh /chemin/vers/clone/garanse [--apply] [--replace]}"
shift
APPLY=0; REPLACE=0
for arg in "$@"; do
  case "$arg" in
    --apply) APPLY=1 ;;
    --replace) REPLACE=1 ;;
    *) echo "Option inconnue : $arg" >&2; exit 1 ;;
  esac
done
DEST="$(cd "$(dirname "$0")/.." && pwd)"
DRY="--dry-run"; [ "$APPLY" = 1 ] && DRY=""

[ -d "$SRC/_posts" ] || { echo "Pas de _posts dans $SRC" >&2; exit 1; }
echo "Source : $SRC ($(ls "$SRC/_posts" | wc -l) posts)"
echo "Cible  : $DEST"
[ "$APPLY" = 0 ] && echo "(dry-run, rien n'est copié)"

if [ "$APPLY" = 1 ] && [ "$REPLACE" = 1 ]; then
  rm -f "$DEST"/_posts/*.markdown "$DEST"/_posts/*.md
  rm -f "$DEST"/_expositions/*.md
  rm -f "$DEST"/assets/images/fullsize/*.JPG "$DEST"/assets/images/fullsize/*.jpg
  rm -rf "$DEST/_expos_fragments"
fi

[ "$APPLY" = 1 ] && mkdir -p "$DEST/_posts" "$DEST/_expositions" "$DEST/assets/images/fullsize"
rsync -a $DRY "$SRC/_posts/" "$DEST/_posts/"
if [ "$APPLY" = 1 ]; then
  # Repair front matter YAML quirks from v1 (tabs, "dimensions:O50"
  # without space) in the synced copies only; v1 stays untouched.
  python3 - "$DEST/_posts" <<'PYEOF'
import re, sys
from pathlib import Path
keys = "layout|title|title_author|date|technique|dimensions|price|image|author|tags|statut|serie|detail_image|titre"
for p in Path(sys.argv[1]).glob("*.m*"):
    text = p.read_text(encoding="utf-8", errors="replace")
    if not text.startswith("---"):
        continue
    head, sep, rest = text.partition("\n---")
    fixed = head.replace("\t", "  ")
    fixed = re.sub(rf"^({keys}):(?=\S)", r"\1: ", fixed, flags=re.M)
    if fixed != head:
        p.write_text(fixed + sep + rest, encoding="utf-8")
PYEOF
fi
[ -d "$SRC/_expositions" ] && rsync -a $DRY "$SRC/_expositions/" "$DEST/_expositions/"
if [ -d "$SRC/assets/images/fullsize" ]; then
  rsync -a $DRY "$SRC/assets/images/fullsize/" "$DEST/assets/images/fullsize/"
else
  echo "Attention : pas de assets/images/fullsize dans la source (clone sparse ?)" >&2
fi

if [ -d "$SRC/expos" ]; then
  for f in "$SRC"/expos/[0-9][0-9][0-9][0-9].md; do
    [ -f "$f" ] || continue
    year="$(basename "$f" .md)"
    echo "expos : $year"
    if [ "$APPLY" = 1 ]; then
      mkdir -p "$DEST/_expos_fragments"
      { printf -- '---\nyear: %s\ntitle: "Expositions %s"\n---\n' "$year" "$year"
        awk 'BEGIN{fm=0} /^---[[:space:]]*$/{fm++; next} fm>=2{print}' "$f" | python3 -c '
import re, sys
months = "JANVIER|FEVRIER|FÉVRIER|MARS|AVRIL|MAI|JUIN|JUILLET|AOUT|AOÛT|SEPTEMBRE|OCTOBRE|NOVEMBRE|DECEMBRE|DÉCEMBRE"
for line in sys.stdin:
    clean = line.replace("\u200b", "").strip()
    if re.fullmatch(months, clean):
        print("\n### " + clean.capitalize() + "\n")
    else:
        print(line, end="")
'
      } > "$DEST/_expos_fragments/$year.md"
    fi
  done
fi

echo "Terminé."
