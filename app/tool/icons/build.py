"""Draws the app's icon font and `lib/src/design/tokens/app_icons.dart`.

`icons.json` holds each icon as a path on a 24 by 24 grid: Tooti's own, and
the ones taken from Lucide (ISC licence, in assets/fonts/). All of them are
drawn with the same 1.9 line and round ends.

    pip install fonttools skia-pathops
    python tool/icons/build.py
"""

import json
from pathlib import Path

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

APP = Path(__file__).resolve().parents[2]
UNIT = 50
EM = 24 * UNIT
LINE = 1.9
FAMILY = "TootiLines"

icons = json.loads((Path(__file__).parent / "icons.json").read_text())
glyphs = {".notdef": TTGlyphPen(None).glyph()}
codes = {}
for i, (name, icon) in enumerate(sorted(icons.items())):
    line = pathops.Path()
    # Stroked at the font's own size, so the curves are not rounded away.
    parse_path(icon["d"], TransformPen(line.getPen(), (UNIT, 0, 0, -UNIT, 0, EM)))
    shape = pathops.Path(line)
    shape.stroke(
        LINE * UNIT, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4
    )
    shape.convertConicsToQuads()
    drawn = pathops.simplify(shape)
    if icon.get("fill"):
        solid = pathops.Path()
        d = icon["d"] if icon["fill"] is True else icon["fill"]
        parse_path(d, TransformPen(solid.getPen(), (UNIT, 0, 0, -UNIT, 0, EM)))
        drawn = pathops.op(drawn, solid, pathops.PathOp.UNION)
    drawn.convertConicsToQuads()
    pen = TTGlyphPen(None)
    drawn.draw(Cu2QuPen(pen, 0.5, reverse_direction=False))
    glyphs[name] = pen.glyph()
    codes[0xE000 + i] = name

font = FontBuilder(EM, isTTF=True)
font.setupGlyphOrder(list(glyphs))
font.setupCharacterMap(codes)
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({n: (EM, glyphs[n].xMin if n in icons else 0) for n in glyphs})
font.setupHorizontalHeader(ascent=EM, descent=0)
font.setupNameTable({"familyName": FAMILY, "styleName": "Regular"})
font.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0)
font.setupPost()
font.save(APP / "assets/fonts/TootiLines.ttf")

rows = []
for code, name in codes.items():
    turns = ", matchTextDirection: true" if icons[name].get("turns") else ""
    rows.append(
        f"  static const {name} = IconData(0x{code:x}, fontFamily: _font{turns});"
    )
(APP / "lib/src/design/tokens/app_icons.dart").write_text(
    "// Written by tool/icons/build.py.\n"
    "import 'package:flutter/widgets.dart';\n\n"
    "/// The app's one set of icons: 1.9 lines with round ends on a 24 grid.\n"
    "/// Arrows turn with the reading direction.\n"
    "abstract final class AppIcons {\n"
    f"  static const _font = '{FAMILY}';\n\n" + "\n".join(rows) + "\n}\n"
)
print(len(icons), "icons")
