#!/usr/bin/env python3
"""Images placeholder pour les posts d'exemple du squelette.

À SUPPRIMER après synchronisation du contenu réel (les vraies images
arrivent dans assets/images/fullsize/ via scripts/sync_content.sh).
Chaque placeholder porte la mention « EXEMPLE » pour ne jamais être
confondu avec une vraie toile.
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets/images/fullsize"

# (nom de fichier, largeur, hauteur, couleurs du dégradé)
SAMPLES = [
    ("20261125-70X100.JPG", 1400, 2000, ((38, 84, 124), (240, 200, 90))),
    ("20261124-60X60.JPG", 1600, 1600, ((20, 90, 110), (200, 230, 240))),
    ("20261006-81X100B.JPG", 1620, 2000, ((90, 50, 130), (240, 180, 200))),
    ("20261002-30X30.JPG", 1200, 1200, ((180, 40, 30), (250, 210, 60))),
    ("20260930-22X27.JPG", 1100, 1350, ((200, 180, 150), (240, 235, 220))),
    ("20201117-O40.JPG", 1600, 1600, ((40, 110, 70), (170, 220, 190))),
]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, w, h, (top, bottom) in SAMPLES:
        img = Image.new("RGB", (w, h))
        draw = ImageDraw.Draw(img)
        for y in range(h):
            t = y / max(h - 1, 1)
            draw.line([(0, y), (w, y)],
                      fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
        if "O40" in name:  # toile ronde : cercle centré sur fond blanc
            mask = Image.new("L", (w, h), 0)
            ImageDraw.Draw(mask).ellipse([0, 0, w - 1, h - 1], fill=255)
            img = Image.composite(img, Image.new("RGB", (w, h), "white"), mask)
            draw = ImageDraw.Draw(img)
        draw.text((40, 40), f"EXEMPLE\n{name}", fill=(255, 255, 255))
        img.save(OUT / name, "JPEG", quality=85)
        print("placeholder", name)


if __name__ == "__main__":
    main()
