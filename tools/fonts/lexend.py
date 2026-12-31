# Makes assets/fonts/LexendDeca-*.ttf from the plain Lexend Deca files:
# lines as high as Keepr's other fonts, and digits of one width (tnum) for
# clocks. Run: python3 tools/fonts/lexend.py <folder with lexend_deca_*.ttf>
import copy
import os
import sys

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fonts")
for name in ("Regular", "Medium", "SemiBold", "Bold", "ExtraBold"):
    f = TTFont(os.path.join(sys.argv[1], f"lexend_deca_{name.lower()}.ttf"))
    unit = f["head"].unitsPerEm
    up, down = round(.966 * unit), round(-.286 * unit)
    f["hhea"].ascent, f["hhea"].descent, f["hhea"].lineGap = up, down, 0
    o = f["OS/2"]
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap = up, down, 0
    o.usWinAscent, o.usWinDescent = max(up, o.usWinAscent), max(-down, o.usWinDescent)

    cmap, hmtx, glyf = f.getBestCmap(), f["hmtx"], f["glyf"]
    digits = [cmap[ord(c)] for c in "0123456789"]
    wide = max(hmtx[d][0] for d in digits)
    same = {}
    order = list(f.getGlyphOrder())
    for d in digits:
        n = d + ".tnum"
        assert n not in order
        g = copy.deepcopy(glyf[d])
        w, side = hmtx[d]
        move = (wide - w) // 2
        if g.isComposite():
            for c in g.components:
                c.x += move
        else:
            g.coordinates.translate((move, 0))
        glyf.glyphs[n] = g
        order.append(n)
        hmtx.metrics[n] = (wide, side + move)
        same[d] = n
    f.setGlyphOrder(order)
    glyf.glyphOrder = order
    for n in same.values():
        glyf[n].recalcBounds(glyf)

    t = f["GSUB"].table
    sub = ot.SingleSubst()
    sub.mapping = same
    look = ot.Lookup()
    look.LookupType, look.LookupFlag, look.SubTable, look.SubTableCount = 1, 0, [sub], 1
    t.LookupList.Lookup.append(look)
    t.LookupList.LookupCount = len(t.LookupList.Lookup)
    rec = ot.FeatureRecord()
    rec.FeatureTag, rec.Feature = "tnum", ot.Feature()
    rec.Feature.FeatureParams = None
    rec.Feature.LookupListIndex = [t.LookupList.LookupCount - 1]
    rec.Feature.LookupCount = 1
    # at the end, so the numbers of the others stay
    t.FeatureList.FeatureRecord.append(rec)
    t.FeatureList.FeatureCount = len(t.FeatureList.FeatureRecord)
    for s in t.ScriptList.ScriptRecord:
        for l in [s.Script.DefaultLangSys] + [x.LangSys for x in s.Script.LangSysRecord]:
            if l:
                l.FeatureIndex.append(t.FeatureList.FeatureCount - 1)
                l.FeatureCount = len(l.FeatureIndex)
    f.save(os.path.join(OUT, f"LexendDeca-{name}.ttf"))
