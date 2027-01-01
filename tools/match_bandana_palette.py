#!/usr/bin/env python3
"""Write a mode's bandana palette from the closest colors in its palette image.

Usage: match_bandana_palette.py PALETTE.png OUTPUT.tres
The CGA and EGA ocean is set by hand (5555ff), so rerunning this for them undoes it.
Closeness is distance in OKLab. Shades never repeat the cloth they belong to.
"""
import sys
from itertools import product
from PIL import Image

# The colors every mode starts from: cherry, ocean, mint, gold, violet.
CLOTHS = ["ff384c", "299cff", "22e6ac", "ffbe27", "ba70ff"]
INK = "180f26"


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def oklab(color):
    r, g, b = (c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in (v / 255 for v in color))
    l = (.4122214708 * r + .5363325363 * g + .0514459929 * b) ** (1 / 3)
    m = (.2119034982 * r + .6806995451 * g + .1073969566 * b) ** (1 / 3)
    s = (.0883024619 * r + .2817188376 * g + .6299787005 * b) ** (1 / 3)
    return (.2104542553 * l + .7936177850 * m - .0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + .4505937099 * s,
            .0259040371 * l + .7827717662 * m - .8086757660 * s)


def distance(a, b):
    return sum((x - y) ** 2 for x, y in zip(oklab(a), oklab(b))) ** .5


def nearest(color, choices):
    return sorted(choices, key=lambda choice: distance(color, choice))


def main(image, output):
    inks = {c[:3] for _, c in Image.open(image).convert("RGBA").getcolors(1 << 20)}
    sources = [rgb(c) for c in CLOTHS]
    # Five different cloths with the smallest total distance.
    options = [nearest(s, inks)[:5] for s in sources]
    cloths = min((p for p in product(*options) if len(set(p)) == 5),
                 key=lambda p: sum(distance(s, c) for s, c in zip(sources, p)))
    dark = [tuple(round(v * .58) for v in s) for s in sources]
    light = [tuple(round(v + (255 - v) * .58) for v in s) for s in sources]
    shadows = [nearest(s, inks - {c})[0] for s, c in zip(dark, cloths)]
    highlights = [nearest(s, inks - {c})[0] for s, c in zip(light, cloths)]
    ink = nearest(rgb(INK), inks)[0]

    def value(c):
        return "Color(%s, 1)" % ", ".join("%.8g" % (v / 255) for v in c)

    def row(colors):
        return "Array[Color]([Color(1, 1, 1, 0), %s])" % ", ".join(map(value, colors))

    with open(output, "w") as file:
        file.write('[gd_resource type="Resource" script_class="BandanaPalette" format=3]\n\n'
                   '[ext_resource type="Script" path="res://core/actors/bandana/bandana_palette.gd" id="1"]\n\n'
                   '[resource]\nscript = ExtResource("1")\n'
                   f'colors = {row(cloths)}\nshadows = {row(shadows)}\nhighlights = {row(highlights)}\nink = {value(ink)}\n')
    for name, colors in (("cloth", cloths), ("shadow", shadows), ("highlight", highlights), ("ink", [ink])):
        print(name, *("%02x%02x%02x" % c for c in colors))


if __name__ == "__main__":
    main(*sys.argv[1:])
