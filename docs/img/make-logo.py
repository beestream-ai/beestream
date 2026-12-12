#!/usr/bin/env python3
"""The beestream logo files, from the site's brand page (the outlined wordmark, so no font is needed).

    python3 docs/img/make-logo.py <path to beestream-site/brand.html>

Writes docs/img/logo.svg (for light pages: honey "bee", ink "stream.ai"), docs/img/logo-dark.svg (white
"stream.ai") and docs/img/mark.svg (the two hexagons)."""
import os
import re
import sys

src = open(sys.argv[1]).read()


def const(name):
    return re.search(rf"const {name} = '([^']*)'", src).group(1)


HONEY, INK, WHITE = const("HONEY"), const("INK"), const("WHITE")
LEFT, RIGHT = const("LEFT_HEX"), const("RIGHT_HEX")
BEE, STREAM = const("WORD_BEE"), const("WORD_STREAM")
hexes = (f'<polygon points="{LEFT}" fill="{HONEY}" stroke="{INK}" stroke-width="2.2" stroke-linejoin="round"/>'
         f'<polygon points="{RIGHT}" fill="{INK}" stroke="{HONEY}" stroke-width="2.2" stroke-linejoin="round"/>')
here = os.path.dirname(os.path.abspath(__file__))


def lockup(text_fill):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0.4 1.1 223 29.3" width="446" height="59">{hexes}'
            f'<g transform="translate(55.65 25.28) scale(0.025885)"><path fill="{HONEY}" d="{BEE}"/>'
            f'<path fill="{text_fill}" d="{STREAM}"/></g></svg>\n')


open(os.path.join(here, "logo.svg"), "w").write(lockup(INK))
open(os.path.join(here, "logo-dark.svg"), "w").write(lockup(WHITE))
open(os.path.join(here, "mark.svg"), "w").write(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0.5 -4.25 40 40" width="128" height="128">{hexes}</svg>\n')
print("logo.svg, logo-dark.svg, mark.svg")
