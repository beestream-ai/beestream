#!/usr/bin/env python3
"""The overview figure: six engines, each one's own extension point, one GPU layer underneath, and the hand-back to
the engine's CPU path. Writes docs/img/overview.svg (light) and docs/img/overview-dark.svg.

    python3 docs/img/make-overview.py"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
THEMES = {
    "overview.svg": dict(bg="#F7F9FC", surface="#FFFFFF", surface2="#EEF3F9", line="#DCE4EE", text="#172033",
                         muted="#4E5B70", acc="#A86C00", fill="#F6C344", on_fill="#2A1D00", sig="#12946A",
                         gpu="#76B900", logo="logo.svg"),
    "overview-dark.svg": dict(bg="#0B0A09", surface="#151310", surface2="#1C1915", line="#2C2721", text="#F2EFE9",
                              muted="#ABA397", acc="#F4D58D", fill="#E1B51B", on_fill="#2A1D00", sig="#62E3B3",
                              gpu="#76B900", logo="logo-dark.svg"),
}
# engine, what runs on the GPU, the hook it plugs into, upstream state (merged state shown in the "sig" colour)
ENGINES = [
    ("Apache Spark", "UDFs RAPIDS declines", "RAPIDS UDF fallback", [("fork, PR to come", False)]),
    ("Apache Flink", "SQL operators", "planner accelerator SPI", [("fork, FLIP to file", False)]),
    ("Trino", "filtered aggregates, joins", "connector apply* hooks", [("#32190 #32191 open", False)]),
    ("Apache Iceberg", "scans, compaction, CDC", "read / rewrite providers", [("#18897 #18898 open", False)]),
    ("Apache Paimon", "primary-key compaction", "CompactRewriterFactory", [("#11209 merged", True), ("#11211 open", False)]),
    ("Apache Fluss", "lake tiering writes", "tiering batch writer", [("#5223 open", False)]),
]
W, H = 1200, 660
FONT = "Inter, 'Segoe UI', Helvetica, Arial, sans-serif"
MONO = "'JetBrains Mono', 'SFMono-Regular', Menlo, Consolas, monospace"


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def logo_group(t, x, y, h):
    """The lockup inlined (GitHub shows no nested <image> of a sibling SVG), scaled to height h."""
    svg = open(os.path.join(HERE, t["logo"])).read()
    inner = re.search(r"<svg[^>]*>(.*)</svg>", svg, re.S).group(1)
    s = h / 29.3
    return f'<g transform="translate({x} {y}) scale({s:.4f}) translate(-0.4 -1.1)">{inner}</g>'


def draw(t):
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" font-family="{FONT}">',
         f'<rect width="{W}" height="{H}" rx="18" fill="{t["bg"]}"/>',
         '<defs><marker id="arr" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" '
         f'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{t["acc"]}"/></marker>'
         '<marker id="back" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" '
         f'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{t["muted"]}"/></marker></defs>',
         logo_group(t, 40, 30, 34),
         f'<text x="{W - 40}" y="54" text-anchor="end" font-size="17" fill="{t["muted"]}">GPU acceleration for the JVM '
         f'data stack, through each engine\'s own extension point</text>']
    # engine cards
    n, gap, x0, y0 = len(ENGINES), 16, 40, 100
    cw = (W - 2 * x0 - gap * (n - 1)) / n
    ch = 150
    for i, (name, what, hook, ups) in enumerate(ENGINES):
        x = x0 + i * (cw + gap)
        cx = x + cw / 2
        o.append(f'<rect x="{x:.1f}" y="{y0}" width="{cw:.1f}" height="{ch}" rx="12" fill="{t["surface"]}" '
                 f'stroke="{t["line"]}" stroke-width="1.5"/>')
        o.append(f'<text x="{cx:.1f}" y="{y0 + 32}" text-anchor="middle" font-size="18" font-weight="700" '
                 f'fill="{t["text"]}">{esc(name)}</text>')
        o.append(f'<text x="{cx:.1f}" y="{y0 + 56}" text-anchor="middle" font-size="13" fill="{t["muted"]}">'
                 f'{esc(what)}</text>')
        o.append(f'<rect x="{x + 10:.1f}" y="{y0 + 72}" width="{cw - 20:.1f}" height="26" rx="6" fill="{t["surface2"]}"/>')
        o.append(f'<text x="{cx:.1f}" y="{y0 + 89}" text-anchor="middle" font-size="11.5" font-family="{MONO}" '
                 f'fill="{t["acc"]}">{esc(hook)}</text>')
        for j, (label, merged) in enumerate(ups):
            o.append(f'<text x="{cx:.1f}" y="{y0 + 118 + j * 17}" text-anchor="middle" font-size="12" '
                     f'font-family="{MONO}" fill="{t["sig"] if merged else t["muted"]}">{esc(label)}</text>')
        # down arrow into the layer, and the dashed hand-back beside it
        o.append(f'<line x1="{cx - 10:.1f}" y1="{y0 + ch + 6}" x2="{cx - 10:.1f}" y2="{y0 + ch + 58}" '
                 f'stroke="{t["acc"]}" stroke-width="2.5" marker-end="url(#arr)"/>')
        o.append(f'<line x1="{cx + 12:.1f}" y1="{y0 + ch + 60}" x2="{cx + 12:.1f}" y2="{y0 + ch + 8}" '
                 f'stroke="{t["muted"]}" stroke-width="1.8" stroke-dasharray="5 4" marker-end="url(#back)"/>')
    # the GPU layer
    ly = y0 + ch + 70
    o.append(f'<rect x="{x0}" y="{ly}" width="{W - 2 * x0}" height="160" rx="14" fill="{t["fill"]}" fill-opacity="0.16" '
             f'stroke="{t["fill"]}" stroke-width="2"/>')
    o.append(f'<text x="{x0 + 24}" y="{ly + 36}" font-size="21" font-weight="700" fill="{t["text"]}">The beestream GPU '
             f'layer, plain JVM jars</text>')
    items = [("TornadoVM", "JIT-compiles plain Java|to CUDA at run time"),
             ("NVIDIA cuDF / cuVS", "Parquet, joins, sorts,|group-by, vector graphs"),
             ("CPU twin", "the same algorithm on the|CPU, to check every answer"),
             ("Exact or hand back", "what can't run exactly goes|back to the engine, with why")]
    iw = (W - 2 * x0 - 48 - 3 * 14) / 4
    for k, (head, sub) in enumerate(items):
        ix = x0 + 24 + k * (iw + 14)
        o.append(f'<rect x="{ix:.1f}" y="{ly + 54}" width="{iw:.1f}" height="84" rx="10" fill="{t["surface"]}" '
                 f'stroke="{t["line"]}"/>')
        o.append(f'<text x="{ix + 14:.1f}" y="{ly + 82}" font-size="15.5" font-weight="700" fill="{t["text"]}">'
                 f'{esc(head)}</text>')
        for m, part in enumerate(sub.split("|")):
            o.append(f'<text x="{ix + 14:.1f}" y="{ly + 102 + m * 16}" font-size="12.5" fill="{t["muted"]}">'
                     f'{esc(part)}</text>')
    # the GPU
    gy = ly + 180
    o.append(f'<rect x="{x0}" y="{gy}" width="{W - 2 * x0}" height="64" rx="14" fill="{t["surface2"]}" '
             f'stroke="{t["line"]}"/>')
    o.append(f'<rect x="{x0}" y="{gy}" width="8" height="64" rx="4" fill="{t["gpu"]}"/>')
    o.append(f'<text x="{x0 + 28}" y="{gy + 40}" font-size="19" font-weight="700" fill="{t["text"]}">NVIDIA GPU</text>')
    o.append(f'<text x="{x0 + 168}" y="{gy + 40}" font-size="15" fill="{t["muted"]}">measured on AWS: L40S, A10G, L4; '
             f'any CUDA 13 GPU (RTX included). Without one, every engine runs exactly as before.</text>')
    o.append(f'<text x="{W - 40}" y="{H - 14}" text-anchor="end" font-size="12" fill="{t["muted"]}">Solid arrow: work '
             f'the GPU layer runs exactly. Dashed: handed back to the engine\'s own CPU path.</text>')
    o.append("</svg>\n")
    return "\n".join(o)


for fname, theme in THEMES.items():
    open(os.path.join(HERE, fname), "w").write(draw(theme))
    print(fname)
