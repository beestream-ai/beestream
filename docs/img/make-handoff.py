#!/usr/bin/env python3
"""The hand-off animation: work items drop from their engine into the GPU layer, or are handed back to the engine
with the reason. Writes docs/img/handoff.gif / handoff-dark.gif and the last frame as handoff-still.png /
handoff-dark-still.png (for readers who prefer reduced motion).

    python3 docs/img/make-handoff.py            (needs Pillow and DejaVu Sans)"""
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 960, 420
THEMES = {
    "handoff": dict(bg="#F7F9FC", surface="#FFFFFF", line="#DCE4EE", text="#172033", muted="#4E5B70",
                    acc="#A86C00", fill="#FBEFCB", edge="#F0B32A", ok="#12946A", back="#B3473A"),
    "handoff-dark": dict(bg="#0B0A09", surface="#151310", line="#2C2721", text="#F2EFE9", muted="#ABA397",
                         acc="#F4D58D", fill="#2A2312", edge="#E1B51B", ok="#62E3B3", back="#F08A7A"),
}
ENGINES = ["Spark", "Flink", "Trino", "Iceberg", "Paimon", "Fluss"]
# (engine, work item, None = runs on the GPU, else the reason it is handed back)
ITEMS = [
    ("Iceberg", "sorted compaction", None),
    ("Paimon", "primary-key compaction", None),
    ("Spark", "UDF with a loop (RAPIDS declined)", None),
    ("Trino", "SUM(...) GROUP BY shipmode", None),
    ("Paimon", "partial-update merge engine", "not the deduplicate engine"),
    ("Flink", "fare anomaly score, 32 models", None),
    ("Trino", "CASE over the joined rows", "CASE is not pushed down"),
    ("Iceberg", "CDC equality deletes -> DVs", None),
    ("Fluss", "tier a 512 MB batch to the lake", None),
    ("Spark", "UDF calling an HTTP client", "not compilable to a kernel"),
]


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/{name}", size)


F_ENG, F_ITEM, F_HEAD, F_SMALL, F_COUNT = font(17, True), font(14), font(19, True), font(13), font(15, True)
CHIP_W, CHIP_H, CHIP_Y = 136, 40, 26
LAYER = (40, 250, W - 40, 340)


def chip_x(engine):
    i = ENGINES.index(engine)
    gap = (W - 80 - 6 * CHIP_W) / 5
    return 40 + i * (CHIP_W + gap)


def base(t, done_ok, done_back, note=None):
    im = Image.new("RGB", (W, H), t["bg"])
    d = ImageDraw.Draw(im)
    for e in ENGINES:
        x = chip_x(e)
        d.rounded_rectangle((x, CHIP_Y, x + CHIP_W, CHIP_Y + CHIP_H), 10, fill=t["surface"], outline=t["line"], width=2)
        d.text((x + CHIP_W / 2, CHIP_Y + CHIP_H / 2), e, font=F_ENG, fill=t["text"], anchor="mm")
    d.rounded_rectangle(LAYER, 14, fill=t["fill"], outline=t["edge"], width=2)
    d.text((LAYER[0] + 20, LAYER[1] + 26), "beestream GPU layer", font=F_HEAD, fill=t["text"], anchor="lm")
    d.text((LAYER[0] + 20, LAYER[1] + 58), "TornadoVM-compiled Java + cuDF / cuVS kernels, every answer checked",
           font=F_SMALL, fill=t["muted"], anchor="lm")
    d.text((W - 60, LAYER[1] + 26), f"on the GPU: {done_ok}", font=F_COUNT, fill=t["ok"], anchor="rm")
    d.text((W - 60, LAYER[1] + 56), f"handed back: {done_back}", font=F_COUNT, fill=t["back"], anchor="rm")
    d.text((W / 2, H - 28), "Exact on the GPU, or handed back to the engine's own CPU path with the reason.",
           font=F_SMALL, fill=t["muted"], anchor="mm")
    if note:
        d.text((W / 2, 205), note[0], font=F_ITEM, fill=note[1], anchor="mm")
    return im, d


def card(d, t, cx, y, text, color):
    w = d.textlength(text, font=F_ITEM) + 26
    d.rounded_rectangle((cx - w / 2, y - 17, cx + w / 2, y + 17), 9, fill=t["surface"], outline=color, width=2)
    d.text((cx, y), text, font=F_ITEM, fill=t["text"], anchor="mm")


def frames(t):
    out, ok, back = [], 0, 0
    for engine, item, reason in ITEMS:
        cx = chip_x(engine) + CHIP_W / 2
        y_top, y_mid, y_low = CHIP_Y + CHIP_H + 22, 160, LAYER[1] + 10
        steps = 10
        for s in range(steps + 1):                       # drop toward the layer
            y = y_top + (y_mid - y_top) * s / steps
            im, d = base(t, ok, back)
            card(d, t, cx, y, item, t["acc"])
            out.append((im, 55))
        if reason is None:
            for s in range(1, 7):                        # into the layer
                y = y_mid + (y_low - y_mid) * s / 6
                im, d = base(t, ok, back)
                card(d, t, cx, y, item, t["ok"])
                out.append((im, 55))
            ok += 1
            im, d = base(t, ok, back, ("on the GPU, same answer", t["ok"]))
            out.append((im, 650))
        else:
            im, d = base(t, ok, back, (f"handed back: {reason}", t["back"]))
            card(d, t, cx, y_mid - 30, item, t["back"])
            out.append((im, 700))
            for s in range(1, 9):                        # back up to the engine
                y = y_mid - 30 - (y_mid - 30 - (CHIP_Y + CHIP_H)) * s / 8
                im, d = base(t, ok, back, (f"handed back: {reason}", t["back"]))
                card(d, t, cx, y, item, t["back"])
                out.append((im, 55))
            back += 1
            im, d = base(t, ok, back)
            out.append((im, 300))
    im, d = base(t, ok, back, (f"{ok} of {ok + back} ran on the GPU; {back} stayed with their engine", t["text"]))
    out.append((im, 2500))
    return out


for name, theme in THEMES.items():
    fr = frames(theme)
    imgs = [f[0].quantize(colors=64, method=0) for f in fr]
    imgs[0].save(os.path.join(HERE, f"{name}.gif"), save_all=True, append_images=imgs[1:],
                 duration=[f[1] for f in fr], loop=0, optimize=True, disposal=1)
    fr[-1][0].save(os.path.join(HERE, f"{name}-still.png"), optimize=True)
    print(name, len(fr), "frames", os.path.getsize(os.path.join(HERE, f"{name}.gif")) // 1024, "KB")
