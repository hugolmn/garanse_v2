#!/usr/bin/env python3
"""Génère les déclinaisons d'images au build, schéma d'URLs actuel conservé :
    <dest>/<taille>/<IMAGE>.jpg   (tailles 240/360/480/720/1080)
depuis les originaux de assets/images/fullsize/.

- Aucun upscale : si l'original est plus petit que la taille cible,
  la déclinaison est générée à la largeur de l'original.
- Idempotent : un fichier à jour (plus récent que l'original) est sauté.
- Aucun commit retour dans la source : en CI on génère dans _site/,
  en local on peut générer dans assets/images/ (gitignoré).

Usage :
    python3 scripts/generate_images.py [--src assets/images/fullsize]
                                       [--dest _site/assets/images]
                                       [--sizes 240,360,480,720,1080,1600]
"""
import argparse
import sys
from pathlib import Path

from PIL import Image, ImageOps

EXTS = {".jpg", ".jpeg", ".png"}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--src", default="assets/images/fullsize")
    ap.add_argument("--dest", default="_site/assets/images")
    ap.add_argument("--sizes", default="240,360,480,720,1080,1600")
    ap.add_argument("--quality", type=int, default=82)
    args = ap.parse_args()

    src, dest = Path(args.src), Path(args.dest)
    sizes = [int(s) for s in args.sizes.split(",") if s.strip()]
    if not src.is_dir():
        print(f"Source introuvable : {src}", file=sys.stderr)
        return 1

    made = skipped = 0
    for original in sorted(src.iterdir()):
        if original.suffix.lower() not in EXTS or not original.is_file():
            continue
        stem = original.stem.lower()  # URLs are lowercased
        for size in sizes:
            out = dest / str(size) / f"{stem}.jpg"
            webp = dest / str(size) / f"{stem}.webp"
            # Existence only: CI restores sizes from cache, whose mtimes
            # predate the fresh checkout. Delete a size to regenerate it.
            if out.is_file() and webp.is_file():
                skipped += 1
                continue
            out.parent.mkdir(parents=True, exist_ok=True)
            with Image.open(original) as img:
                img = ImageOps.exif_transpose(img).convert("RGB")
                if img.width > size:
                    height = round(img.height * size / img.width)
                    img = img.resize((size, height), Image.LANCZOS)
                if not out.is_file():
                    img.save(out, "JPEG", quality=args.quality, optimize=True,
                             progressive=True)
                if not webp.is_file():
                    img.save(webp, "WEBP", quality=80, method=4)
            made += 1
    print(f"Images : {made} générée(s), {skipped} déjà à jour "
          f"({src} -> {dest}, tailles {sizes})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
