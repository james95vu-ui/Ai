#!/usr/bin/env python3
"""Original Vainakh-inspired display lettering. Generates an installable TTF for Godot.
Only headings, uppercase lettering and digits use this font; body text uses the regular UI font.
All glyph outlines are authored here; no third-party font is copied.
"""
from pathlib import Path
from math import hypot
import sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

# Coordinates are on a 12 x 14 design grid, y increases upwards.
# Architectural capitals have a high waist, tapered terminals and compact proportions.
# A stroke is a sequence of nodes; closed contours are formed from overlapping solid strips.
GLYPHS = {
"А": (10, [[(1,0),(5,14),(9,0)],[(2.8,5.1),(7.2,5.1)]]),
"Б": (10, [[(2,0),(2,14),(8.5,14)],[(2,7.5),(6,7.5),(8.5,6),(9,3.8),(8,1),(6,0),(2,0)]]),
"В": (10, [[(2,0),(2,14)],[(2,14),(6.1,14),(8.5,12.5),(8.5,10),(6.1,7.5),(2,7.5)],[(6.1,7.5),(9,6),(9,2.4),(6.5,0),(2,0)]]),
"Г": (9, [[(2,0),(2,14),(8.2,14)]]),
"Д": (12, [[(2,0),(4,3),(5.1,14),(9,14),(9,0)],[(1,0),(11,0)],[(1,0),(1,-2)],[(11,0),(11,-2)]]),
"Е": (9, [[(8,14),(2,14),(2,0),(8.4,0)],[(2,7.3),(7.1,7.3)]]),
"Ё": (9, [[(8,14),(2,14),(2,0),(8.4,0)],[(2,7.3),(7.1,7.3)],[(3.3,16),(3.3,16.3)],[(6.4,16),(6.4,16.3)]]),
"Ж": (14, [[(7,0),(7,14)],[(1,14),(5.2,7.8),(1,0)],[(13,14),(8.8,7.8),(13,0)],[(5.2,7.8),(8.8,7.8)]]),
"З": (10, [[(1.7,12.5),(4,14),(7,14),(8.8,12),(8.6,9.5),(6.5,7.5),(4,7.5)],[(6.5,7.5),(9,5.5),(9,2.2),(6.6,0),(3.5,0),(1.2,1.5)]]),
"И": (11, [[(2,14),(2,0),(9,14),(9,0)]]),
"Й": (11, [[(2,14),(2,0),(9,14),(9,0)],[(3.6,16.2),(5.5,15),(7.4,16.2)]]),
"К": (11, [[(2,0),(2,14)],[(2,7.2),(8.9,14)],[(4.6,9.7),(9,0)]]),
"Л": (11, [[(1,0),(3,3),(4.5,14),(9,14),(9,0)]]),
"М": (13, [[(2,0),(2,14),(6.5,5.5),(11,14),(11,0)]]),
"Н": (11, [[(2,0),(2,14)],[(9,0),(9,14)],[(2,7.2),(9,7.2)]]),
"О": (11, [[(5.5,14),(2.6,13),(1.5,10),(1.5,4),(2.6,1),(5.5,0),(8.4,1),(9.5,4),(9.5,10),(8.4,13),(5.5,14)]]),
"П": (11, [[(2,0),(2,14),(9,14),(9,0)]]),
"Р": (10, [[(2,0),(2,14),(6,14),(8.5,12.3),(8.8,9.3),(6.3,7.2),(2,7.2)]]),
"С": (11, [[(9.3,12.5),(7.5,14),(4.2,14),(1.6,11),(1.6,3),(4.2,0),(7.5,0),(9.3,1.6)]]),
"Т": (11, [[(1,14),(10,14)],[(5.5,14),(5.5,0)]]),
"У": (10, [[(1,14),(5.5,5.8)],[(9,14),(4,1.8),(2.6,0),(1,0)]]),
"Ф": (13, [[(6.5,0),(6.5,14)],[(6.5,12),(3,12),(1.3,9),(1.3,5),(3,2),(6.5,2),(10,2),(11.7,5),(11.7,9),(10,12),(6.5,12)]]),
"Х": (11, [[(1.6,14),(9.4,0)],[(9.4,14),(1.6,0)]]),
"Ц": (12, [[(2,14),(2,0),(9,0),(9,14)],[(9,0),(11,0),(11,-2)]]),
"Ч": (11, [[(2,14),(2,9),(3.5,7.2),(6,7.2),(9,8.5)],[(9,0),(9,14)]]),
"Ш": (15, [[(2,14),(2,0),(13,0),(13,14)],[(7.5,14),(7.5,0)]]),
"Щ": (16, [[(2,14),(2,0),(13,0),(13,14)],[(7.5,14),(7.5,0)],[(13,0),(15,0),(15,-2)]]),
"Ъ": (12, [[(1,14),(4,14),(4,0),(8,0),(10.5,2),(10.5,5.5),(8,7.2),(4,7.2)]]),
"Ы": (14, [[(2,14),(2,0),(6,0),(8.5,2),(8.5,5.5),(6,7.2),(2,7.2)],[(12,0),(12,14)]]),
"Ь": (10, [[(2,14),(2,0),(6,0),(8.5,2),(8.5,5.5),(6,7.2),(2,7.2)]]),
"Э": (11, [[(1.5,12.5),(3.5,14),(6.8,14),(9.4,11),(9.4,3),(6.8,0),(3.5,0),(1.5,1.6)],[(4,7.4),(9.4,7.4)]]),
"Ю": (15, [[(2,0),(2,14)],[(2,7),(5.7,7)],[(9.7,14),(6.9,13),(5.7,10),(5.7,4),(6.9,1),(9.7,0),(12.5,1),(13.6,4),(13.6,10),(12.5,13),(9.7,14)]]),
"Я": (11, [[(9,0),(9,14),(5,14),(2.2,12.2),(2.2,9.4),(5,7.2),(9,7.2)],[(5.5,7.2),(1.5,0)]]),
"0": (10, [[(5,14),(2.4,13),(1.5,10),(1.5,4),(2.4,1),(5,0),(7.6,1),(8.5,4),(8.5,10),(7.6,13),(5,14)]]),
"1": (10, [[(2.8,11),(5.5,14),(5.5,0)],[(2.5,0),(8.5,0)]]),
"2": (10, [[(1.5,11.8),(3.5,14),(6.8,14),(8.5,12),(8.5,9.8),(1.6,0),(8.8,0)]]),
"3": (10, [[(1.5,12.5),(3.5,14),(6.8,14),(8.5,12),(8.5,10),(6.3,7.5),(3.8,7.5)],[(6.3,7.5),(8.7,5.2),(8.7,2.2),(6.4,0),(3.3,0),(1.5,1.5)]]),
"4": (10, [[(6.9,0),(6.9,14),(1.4,4.6),(9,4.6)]]),
"5": (10, [[(8.5,14),(2,14),(1.7,7.6),(5.9,7.6),(8.4,5.4),(8.4,2.4),(6.4,0),(3.4,0),(1.5,1.4)]]),
"6": (10, [[(8.3,12.7),(6.6,14),(3.5,14),(1.7,10.8),(1.7,3),(3.6,0),(6.5,0),(8.5,2.2),(8.5,5.4),(6.5,7.3),(3.8,7.3),(1.7,5.7)]]),
"7": (10, [[(1.5,14),(8.7,14),(3.9,0)]]),
"8": (10, [[(5,14),(2.2,12.8),(2.2,10),(5,7.5),(7.8,10),(7.8,12.8),(5,14)],[(5,7.5),(1.6,5),(1.6,2.1),(5,0),(8.4,2.1),(8.4,5),(5,7.5)]]),
"9": (10, [[(8.3,8.5),(6.4,6.7),(3.6,6.7),(1.6,8.7),(1.6,12),(3.6,14),(6.5,14),(8.3,11),(8.3,3.2),(6.5,0),(3.5,0),(1.8,1.3)]]),
"+": (10, [[(1.5,7),(8.5,7)],[(5,3.5),(5,10.5)]]),
"−": (10, [[(1.5,7),(8.5,7)]]),
"-": (7, [[(1,6),(6,6)]]),
"—": (13, [[(1,6),(12,6)]]),
".": (4, [[(2,0),(2,.4)]]),
",": (4, [[(2.3,.5),(1.4,-1.7)]]),
":": (4, [[(2,3),(2,3.3)],[(2,9),(2,9.3)]]),
"/": (9, [[(1.4,0),(7.6,14)]]),
"•": (5, [[(2.5,6.5),(2.5,7.2)]]),
"!": (4, [[(2,4),(2,14)],[(2,0),(2,.4)]]),
"%": (13, [[(2,0),(11,14)],[(3,14),(1.4,12.5),(3,11),(4.6,12.5),(3,14)],[(10,3),(8.4,1.5),(10,0),(11.6,1.5),(10,3)]]),
"×": (10, [[(2,3.8),(8,10.2)],[(2,10.2),(8,3.8)]]),
" ": (4.8, []),
}
# Latin capitals with common forms plus distinct letters.
for latin, cyr in zip("ABCEHKMOPTXY", "АВСЕНКМОРТХУ"):
    GLYPHS[latin] = GLYPHS[cyr]
GLYPHS.update({
    "D": (11, [[(2,0),(2,14),(5.8,14),(8.7,11),(9.5,7),(8.7,3),(5.8,0),(2,0)]]),
    "F": (9, [[(2,0),(2,14),(8.2,14)],[(2,7.4),(7,7.4)]]),
    "G": (11, [[(9.2,12.5),(7.2,14),(4.2,14),(1.6,11),(1.6,3),(4.2,0),(7.5,0),(9.4,2),(9.4,6.5),(6,6.5)]]),
    "I": (5, [[(2.5,0),(2.5,14)]]),
    "J": (9, [[(7,14),(7,3),(5,0),(2,0),(1,1.5)]]),
    "L": (9, [[(2,14),(2,0),(8,0)]]),
    "N": (11, [[(2,0),(2,14),(9,0),(9,14)]]),
    "Q": (11, GLYPHS["О"][1]+[[(6.2,3),(10,-1.5)]]),
    "R": (10, GLYPHS["Р"][1]+[[(5.2,7.2),(9,0)]]),
    "S": (10, [[(8.5,12.4),(6.6,14),(3.4,14),(1.6,12),(1.6,9.5),(8.4,5.1),(8.4,2.1),(6.5,0),(3.4,0),(1.5,1.5)]]),
    "U": (11, [[(2,14),(2,3),(4.1,0),(6.9,0),(9,3),(9,14)]]),
    "V": (10, [[(1,14),(5,0),(9,14)]]),
    "W": (15, [[(1,14),(4,0),(7.5,10),(11,0),(14,14)]]),
    "Y": (10, [[(1,14),(5,7),(9,14)],[(5,7),(5,0)]]),
    "Z": (10, [[(1.4,14),(8.6,14),(1.4,0),(8.6,0)]])
})

def glyph_name(c):
    return "uni%04X" % ord(c)

def make_glyph(strokes, small=False):
    pen = TTGlyphPen(None)
    scale = 45
    def polygon(points):
        # All filled outlines have the same winding.
        pts = [(round(x*scale), round(y*scale)) for x,y in points]
        area = sum(pts[i][0]*pts[(i+1)%len(pts)][1]-pts[(i+1)%len(pts)][0]*pts[i][1] for i in range(len(pts)))
        if area > 0:
            pts.reverse()
        if len(set(pts)) < 3:
            return
        pen.moveTo(pts[0])
        for point in pts[1:]:
            pen.lineTo(point)
        pen.closePath()
    def terminal(x,y):
        polygon([(x-.46,y-.23),(x+.46,y-.23),(x+.46,y+.23),(x-.46,y+.23)])
    for path in strokes:
        if len(path) < 2:
            continue
        for (x,y),(xx,yy) in zip(path,path[1:]):
            dx,dy=xx-x,yy-y
            length=hypot(dx,dy)
            if length < 1e-6:
                continue
            # Thick architectural uprights, thinner horizontal and diagonal accents.
            width = .91 if abs(dx)<.3*abs(dy) else (.61 if abs(dy)<.28*abs(dx) else .74)
            nx,ny=-dy/length*width/2,dx/length*width/2
            ex,ey=dx/length*.14,dy/length*.14
            polygon([(x-ex+nx,y-ey+ny),(xx+ex+nx,yy+ey+ny),(xx+ex-nx,yy+ey-ny),(x-ex-nx,y-ey-ny)])
        for x,y in path:
            polygon([(x-.27,y),(x,y+.27),(x+.27,y),(x,y-.27)])
        if abs(path[0][1]) < .2 or abs(path[0][1]-14)<.2:
            terminal(*path[0])
        if abs(path[-1][1]) < .2 or abs(path[-1][1]-14)<.2:
            terminal(*path[-1])
    return pen.glyph()

def build(out):
    fb=FontBuilder(1000,isTTF=True)
    order=[".notdef"]+[glyph_name(c) for c in GLYPHS]
    cmap={ord(c):glyph_name(c) for c in GLYPHS}
    # Display face is intentionally uppercase; lower-case heading input maps to the capital.
    for c in list(GLYPHS):
        lo=c.lower()
        if len(lo)==1 and lo!=c:
            cmap[ord(lo)]=glyph_name(c)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    glyphs={".notdef":TTGlyphPen(None).glyph()}
    metrics={".notdef":(550,0)}
    for c,(width,strokes) in GLYPHS.items():
        name=glyph_name(c)
        glyph=make_glyph(strokes)
        glyphs[name]=glyph
        metrics[name]=(round(width*45+55),0)
    fb.setupGlyf(glyphs)
    # Use actual left-side bearings to prevent unwanted shifts.
    for name,glyph in glyphs.items():
        metrics[name]=(metrics[name][0],int(getattr(glyph,"xMin",0)))
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=850,descent=-180)
    fb.setupNameTable({"familyName":"Vozrozhdenie Towers","styleName":"Regular","uniqueFontIdentifier":"VozrozhdenieTowers-1.0","fullName":"Vozrozhdenie Towers","psName":"VozrozhdenieTowers-Regular","version":"Version 1.0","copyright":"Original lettering for Vozrozhdenie game"})
    fb.setupOS2(sTypoAscender=850,sTypoDescender=-180,usWinAscent=850,usWinDescent=180,sxHeight=630,sCapHeight=630)
    fb.setupPost()
    out.parent.mkdir(parents=True,exist_ok=True)
    fb.save(str(out))
    from fontTools.ttLib import TTFont
    with TTFont(str(out)) as f:
        assert all(ord(c) in f.getBestCmap() for c in "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ0123456789")
        assert f["maxp"].numGlyphs >= 70
    print("Generated",out,len(order),"glyphs",len(cmap),"mapped characters")

if __name__=="__main__":
    build(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/"ui/fonts/vozrozhdenie_display.ttf")
