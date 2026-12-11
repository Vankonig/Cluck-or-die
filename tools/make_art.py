#!/usr/bin/env python3
"""Original pixel-art for 'Cluck or Die' — all sprites drawn from scratch in code.

Sprites are authored on a small native grid (1 grid cell = 1 chunky pixel),
given a dark auto-outline, then upscaled x4 with NEAREST. No third-party art,
no emojis, no traced references.
Outputs:
  CluckOrDie/Assets.xcassets/<name>.imageset/<name>.png (+ Contents.json)
  CluckOrDie/Assets.xcassets/AppIcon.appiconset/icon-1024.png (+ Contents.json)
  AssetsBase64/<name>.png.b64  (UTF-8-safe copies for the GitHub connector)
  art-contact-sheet.png
"""
import base64, json, math, os, random
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
XC = os.path.join(ROOT, "CluckOrDie", "Assets.xcassets")
B64 = os.path.join(ROOT, "AssetsBase64")

def C(h, a=255):
    h = h.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)

OUT   = C("1b1430")   # universal dark-violet outline
WHITE = C("fdfbf4"); CREAM = C("f3e9d2"); SHADE = C("c9d4e8"); SHADE2 = C("9fb0d0")
RED   = C("e63946"); RED_D = C("b01e33"); PINK = C("ff8fa3")
ORNG  = C("f59e0b"); ORNG_D = C("c96a06"); YEL = C("ffd23f")
TEAL  = C("14b8a6"); TEAL_D = C("0b7a6e")
BLACK = C("221a33")

def new(w, h): return Image.new("RGBA", (w, h), (0, 0, 0, 0))

def outline(img, color=OUT):
    """1px outline around every opaque region."""
    w, h = img.size; px = img.load(); out = new(w, h); op = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0 and any(
                0 <= x+dx < w and 0 <= y+dy < h and px[x+dx, y+dy][3] > 0
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1))):
                op[x, y] = color
    out.alpha_composite(img)
    return out

def finish(img, scale=4, ol=True):
    if ol: img = outline(img)
    return img.resize((img.width*scale, img.height*scale), Image.NEAREST)

def pts(d, coords, color):
    for x, y in coords: d.point((x, y), fill=color)

def eyes(d, lx, rx, y, color=BLACK, h=3, angry=True):
    """Two 2-wide eyes with shine + optional determined/angry brows."""
    for x in (lx, rx):
        d.rectangle([x, y, x+1, y+h-1], fill=color)
        d.point((x, y), fill=WHITE)
    if angry:
        d.line([lx-1, y-2, lx+1, y-1], fill=BLACK)
        d.line([rx+2, y-2, rx, y-1], fill=BLACK)

# ---------------------------------------------------------------- characters
def chicken(frame=1):
    """Hero: ONE pear silhouette (head+body), big comb, determined brows.
    Separate head/body outlines and a chest scarf were tried first and read
    as a penguin/robot at game size — this clean mascot shape reads instantly."""
    img = new(24, 24); d = ImageDraw.Draw(img)
    for tip, col in (((1,9), C("a9bcd8")), ((3,7), C("cbd8ec"))):   # tail peeking left
        d.polygon([tip, (tip[0]+3, tip[1]+1), (8,16), (4,17)], fill=col, outline=OUT)
    if frame == 1:   # planted stride
        for x in (8, 15):
            d.line([x,20,x,22], fill=ORNG_D); d.line([x-2,22,x+2,22], fill=ORNG)
            d.point((x,21), fill=ORNG)
    else:            # one foot kicked up behind
        d.line([9,20,8,22], fill=ORNG_D); d.line([6,22,10,22], fill=ORNG)
        d.line([15,20,18,19], fill=ORNG_D)
        pts(d, [(18,18),(19,18),(19,19),(19,20),(18,20)], ORNG)
    d.ellipse([5,3,18,13], fill=WHITE)                              # cranium
    d.ellipse([4,8,19,21], fill=WHITE)                              # body
    d.ellipse([8,14,15,20], fill=CREAM)                             # belly
    d.arc([5,9,19,21], 300, 60, fill=SHADE); d.arc([6,10,19,21], 320, 50, fill=SHADE)
    d.arc([6,4,18,13], 300, 40, fill=SHADE)
    if frame == 1:   # wings tucked like fists
        for s_ in (0, 1):
            m = (lambda x: 23-x) if s_ else (lambda x: x)
            d.polygon([(m(6),12),(m(2),13),(m(2),17),(m(5),19),(m(7),16)],
                      fill=C("e6edf8"), outline=OUT)
            d.line([m(4),14,m(4),17], fill=SHADE2); d.line([m(6),14,m(6),16], fill=SHADE)
    else:            # wings flared mid-stride
        for s_ in (0, 1):
            m = (lambda x: 23-x) if s_ else (lambda x: x)
            d.polygon([(m(6),13),(m(1),10),(m(0),13),(m(3),14),(m(2),16),(m(6),16)],
                      fill=C("e6edf8"), outline=OUT)
            d.line([m(2),13,m(5),14], fill=SHADE2)
    # comb: three round lobes sitting on the crown
    d.ellipse([8,2,10,4], fill=RED); d.ellipse([10,1,13,4], fill=RED)
    d.ellipse([13,2,15,4], fill=RED)
    pts(d, [(9,2),(11,1),(14,2)], PINK)
    pts(d, [(10,3),(13,3)], RED_D)
    # face: angry brows over bright eyes
    d.line([6,5,8,6], fill=BLACK); d.line([17,5,15,6], fill=BLACK)
    for x in (7, 15):
        d.rectangle([x,7,x+1,9], fill=BLACK); d.point((x,7), fill=WHITE)
    pts(d, [(6,11),(17,11)], C("f3c6b3"))
    # wattles first, then a hand-mapped pointed beak over them
    pts(d, [(9,12),(9,13),(10,13),(10,14)], RED)
    pts(d, [(14,12),(14,13),(13,13),(13,14)], RED)
    pts(d, [(10,9),(11,9)], YEL); pts(d, [(12,9),(13,9)], ORNG)
    pts(d, [(9,10),(10,10),(11,10),(12,10),(13,10)], ORNG); d.point((14,10), fill=ORNG_D)
    pts(d, [(10,11),(11,11),(12,11),(13,11)], ORNG_D)
    pts(d, [(11,12),(12,12)], ORNG_D)
    return img

def chick():
    img = new(16, 16); d = ImageDraw.Draw(img)
    for x in (5, 10):
        d.line([x,13,x,14], fill=ORNG_D); d.line([x-1,14,x+1,14], fill=ORNG)
    d.ellipse([1,3,14,13], fill=C("ffd94d"), outline=OUT)     # one big round fluffball
    d.ellipse([5,9,10,12], fill=C("ffe89a"))                   # belly
    d.arc([2,4,14,13], 300, 60, fill=C("f0b429"))
    for s in (0, 1):                                           # stubby wings
        m = (lambda x: 15-x) if s else (lambda x: x)
        d.polygon([(m(3),7),(m(0),9),(m(1),12),(m(4),11)], fill=C("f7c948"), outline=OUT)
    pts(d, [(7,2),(6,1),(8,2),(9,1)], C("f0b429"))             # two-feather tuft
    eyes(d, 4, 10, 6, h=3, angry=False)
    pts(d, [(4,8),(10,8)], WHITE)                              # extra sparkle
    d.polygon([(6,8),(9,8),(8,10),(7,10)], fill=ORNG, outline=OUT)
    pts(d, [(3,9),(12,9)], PINK)                               # cheeks
    return img

def fox():
    img = new(24, 24); d = ImageDraw.Draw(img)
    FUR, FUR_D, FUR_L = C("e8722a"), C("b94f16"), C("f79c4e")
    # big bushy tail curling up the right side, white tip
    d.polygon([(16,20),(21,19),(22,13),(20,8),(17,10),(18,15),(15,17)], fill=FUR, outline=OUT)
    d.polygon([(20,8),(22,13),(19,13),(18,10),(17,10)], fill=WHITE, outline=OUT)
    d.line([19,16,20,18], fill=FUR_D)
    # legs / dark paws
    for x in (7, 14):
        d.rectangle([x,19,x+2,22], fill=C("4a2c20"), outline=OUT)
    # body
    d.ellipse([5,11,17,21], fill=FUR, outline=OUT)
    d.ellipse([8,14,14,20], fill=CREAM)
    d.arc([6,12,17,21], 300, 60, fill=FUR_D)
    d.polygon([(6,13),(3,15),(4,19),(7,19),(8,15)], fill=FUR_D, outline=OUT)  # arm
    pts(d, [(4,18),(5,18)], C("4a2c20"))
    # ears: tall, dark tips
    for s in (0, 1):
        m = (lambda x: 21-x) if s else (lambda x: x)
        d.polygon([(m(5),7),(m(4),1),(m(9),3),(m(9),7)], fill=FUR, outline=OUT)
        d.polygon([(m(4),1),(m(6),2),(m(5),5)], fill=C("4a2c20"))
        d.polygon([(m(6),6),(m(6),3),(m(8),4),(m(8),6)], fill=C("7a3b2e"))
    # head + white cheeks + pointed muzzle
    d.ellipse([4,4,17,13], fill=FUR, outline=OUT)
    d.polygon([(4,9),(8,8),(10,12),(7,13),(5,12)], fill=WHITE)
    d.polygon([(17,9),(13,8),(11,12),(14,13),(16,12)], fill=WHITE)
    d.polygon([(8,9),(13,9),(11,14),(10,14)], fill=C("fff3e0"), outline=OUT)
    d.ellipse([9,11,12,13], fill=BLACK)                        # nose
    pts(d, [(10,11)], C("6b5b8f"))
    pts(d, [(9,14),(12,14)], WHITE)                            # little fangs
    d.arc([5,5,17,13], 290, 40, fill=FUR_D)
    pts(d, [(7,5),(8,5)], FUR_L)
    # sly green eyes, half-lidded
    for x in (6, 13):
        d.rectangle([x,7,x+1,9], fill=C("2f7d4f"))
        d.rectangle([x,7,x+1,7], fill=BLACK)
        d.point((x,8), fill=WHITE)
    d.line([5,6,8,6], fill=BLACK); d.line([13,6,16,6], fill=BLACK)
    return img

def rat():
    img = new(20, 20); d = ImageDraw.Draw(img)
    G, G_D, G_L = C("8d8fa8"), C("62637e"), C("b9bbd0")
    # long pink tail snaking out to the right
    tail = [(14,17),(17,17),(18,15),(17,12),(18,10),(18,7)]
    d.line(tail, fill=C("d98a9e"), width=2)
    d.line(tail, fill=C("eda9ba"))
    for x in (5, 12):                                          # feet
        d.ellipse([x,17,x+3,18], fill=C("d98a9e"), outline=OUT)
    d.ellipse([3,8,15,18], fill=G, outline=OUT)                # hunched body
    d.ellipse([6,11,12,17], fill=G_L)
    d.arc([4,9,15,18], 290, 60, fill=G_D)
    for s in (0, 1):                                           # little clawed arms
        m = (lambda x: 18-x) if s else (lambda x: x)
        d.polygon([(m(5),11),(m(2),13),(m(3),15),(m(5),14)], fill=G_D, outline=OUT)
        pts(d, [(m(2),15),(m(3),16)], C("eda9ba"))
    # round ears
    for cx in (4, 13):
        d.ellipse([cx,1,cx+4,6], fill=G, outline=OUT)
        d.ellipse([cx+1,2,cx+3,5], fill=C("eda9ba"))
    # head with pointed snout
    d.ellipse([4,4,14,12], fill=G, outline=OUT)
    d.polygon([(6,9),(12,9),(10,13),(8,13)], fill=G_L, outline=OUT)
    d.ellipse([8,11,10,13], fill=C("e56b8a"), outline=OUT)    # nose
    d.rectangle([8,13,8,14], fill=WHITE); d.rectangle([10,13,10,14], fill=WHITE)  # teeth
    for x in (6, 11):                                          # beady red eyes
        d.rectangle([x,7,x+1,9], fill=C("c81e3a")); d.point((x,7), fill=WHITE)
        d.point((x+1,8), fill=BLACK)
    d.line([5,6,7,6], fill=BLACK); d.line([11,6,13,6], fill=BLACK)
    for dy in (10, 11):                                        # whiskers
        d.line([6,dy,2,dy-1], fill=C("d7d9e8")); d.line([12,dy,16,dy-1], fill=C("d7d9e8"))
    pts(d, [(7,5),(8,5)], G_L)
    return img

def raccoon():
    img = new(24, 24); d = ImageDraw.Draw(img)
    G, G_D, G_L = C("9aa0b8"), C("6b718c"), C("d5d9ea")
    # striped tail up the right side
    d.polygon([(16,21),(21,20),(22,13),(20,7),(17,9),(18,15),(15,18)], fill=G, outline=OUT)
    for y, x0, x1 in ((9,18,21),(12,18,22),(15,17,21),(18,17,20)):
        d.line([x0,y,x1,y+1], fill=C("333850"), width=2)
    d.polygon([(20,7),(17,9),(18,11),(21,10)], fill=C("333850"))
    for x in (7, 13):
        d.ellipse([x,20,x+3,22], fill=C("333850"), outline=OUT)
    d.ellipse([4,11,17,21], fill=G, outline=OUT)               # chonky body
    d.ellipse([7,14,14,20], fill=G_L)
    d.arc([5,12,17,21], 300, 60, fill=G_D)
    d.polygon([(5,13),(2,15),(3,19),(6,19),(7,15)], fill=G_D, outline=OUT)
    pts(d, [(3,18),(4,18),(3,19)], C("333850"))                # grabby paw
    # ears with pale rims
    for s in (0, 1):
        m = (lambda x: 21-x) if s else (lambda x: x)
        d.polygon([(m(5),7),(m(4),2),(m(9),3),(m(9),7)], fill=G_L, outline=OUT)
        d.polygon([(m(6),6),(m(6),3),(m(8),4)], fill=C("333850"))
    # pale face, then the bandit mask
    d.ellipse([4,4,17,14], fill=G, outline=OUT)
    d.ellipse([6,6,15,13], fill=C("e8eaf4"))
    d.polygon([(4,7),(8,6),(10,8),(12,6),(17,7),(16,10),(12,10),(10,9),(8,10),(5,10)],
              fill=C("2b2f47"))
    d.polygon([(8,10),(13,10),(11,14),(10,14)], fill=WHITE, outline=OUT)  # muzzle
    d.ellipse([9,11,12,13], fill=BLACK)
    pts(d, [(10,11)], C("6b5b8f")); pts(d, [(9,14),(12,14)], WHITE)
    for x in (6, 13):                                          # eyes shining in the mask
        d.rectangle([x,7,x+1,9], fill=C("ffb020"))
        d.rectangle([x+1,7,x+1,8], fill=BLACK); d.point((x,7), fill=WHITE)
    d.line([10,4,10,6], fill=G_D); d.line([11,4,11,6], fill=G_D)  # forehead stripe
    return img

def bat(frame=1):
    img = new(22, 22); d = ImageDraw.Draw(img)
    P, P_D, P_L = C("7c4dbd"), C("55307f"), C("b794e6")
    MEM, MEM_D = C("5b3a8e"), C("3d2566")
    for s in (0, 1):                                           # scalloped wings
        m = (lambda x: 21-x) if s else (lambda x: x)
        if frame == 1:   # wings raised: broad membrane, scalloped trailing edge
            wing = [(m(8),7),(m(3),2),(m(0),1),(m(0),6),(m(3),6),(m(2),10),(m(5),9),(m(6),12),(m(8),12)]
            bones = [((m(8),9),(m(1),2)), ((m(8),10),(m(1),6)), ((m(8),11),(m(3),9))]
        else:            # wings swept down
            wing = [(m(8),7),(m(2),7),(m(0),9),(m(0),15),(m(3),13),(m(4),17),(m(6),14),(m(8),15)]
            bones = [((m(8),9),(m(1),9)), ((m(8),11),(m(1),14)), ((m(8),12),(m(4),16))]
        d.polygon(wing, fill=MEM, outline=OUT)
        for a, b in bones: d.line([a, b], fill=MEM_D)
        d.line([wing[0], wing[2]], fill=P_L)
    # dangling feet
    for x in (9, 12):
        d.line([x,17,x,19], fill=P_D); pts(d, [(x-1,19),(x+1,19)], P_D)
    # tall ears, pink inside
    for s in (0, 1):
        m = (lambda x: 21-x) if s else (lambda x: x)
        d.polygon([(m(7),7),(m(7),2),(m(10),4),(m(10),7)], fill=P, outline=OUT)
        d.polygon([(m(8),6),(m(8),4),(m(9),5)], fill=C("e58bb1"))
    d.ellipse([6,5,15,18], fill=P, outline=OUT)                # body+head
    d.ellipse([8,11,13,17], fill=P_L)                          # belly
    d.arc([7,6,15,18], 300, 60, fill=P_D)
    pts(d, [(10,4),(11,3),(11,5)], P_D)                        # hair tuft
    for x in (8, 12):                                          # glowing red eyes
        d.rectangle([x,8,x+1,10], fill=C("ff3355")); d.point((x,8), fill=WHITE)
        d.point((x+1,9), fill=BLACK)
    d.line([7,7,9,7], fill=BLACK); d.line([12,7,14,7], fill=BLACK)
    d.ellipse([10,10,11,11], fill=C("e58bb1"))                 # nose
    d.arc([8,9,13,14], 20, 160, fill=BLACK)                    # grin
    d.polygon([(8,12),(9,12),(8,14)], fill=WHITE)              # fangs
    d.polygon([(12,12),(13,12),(13,14)], fill=WHITE)
    return img

def chef():
    img = new(40, 40); d = ImageDraw.Draw(img)
    SKIN, SKIN_D = C("f2b98a"), C("d18a5a")
    # legs: checked pants + shoes
    for x in (13, 21):
        d.rectangle([x,32,x+5,37], fill=C("3d4470"), outline=OUT)
        for yy in (34, 36): d.line([x,yy,x+5,yy], fill=C("2a2f52"))
        d.line([x+2,32,x+2,37], fill=C("2a2f52"))
        d.ellipse([x-1,37,x+6,39], fill=C("2b2135"), outline=OUT)
    # big knife, raised in his right hand (viewer right)
    d.polygon([(32,16),(34,3),(38,1),(39,3),(37,17)], fill=C("c9d4e8"), outline=OUT)
    d.polygon([(35,3),(38,1),(38,6),(36,12)], fill=WHITE)
    d.line([34,16,36,5], fill=C("8fa2c4"))
    pts(d, [(37,3)], WHITE)
    d.rectangle([32,16,35,19], fill=C("5a3a22"), outline=OUT)  # handle
    # arms: knife arm up, other arm brandishing a ladle
    d.polygon([(27,19),(32,15),(35,18),(29,23)], fill=WHITE, outline=OUT)
    d.ellipse([31,17,35,21], fill=SKIN, outline=OUT)           # fist on handle
    d.polygon([(12,19),(6,22),(5,26),(11,25)], fill=WHITE, outline=OUT)
    d.line([6,24,2,16], fill=C("9fb0d0"), width=2)             # ladle handle
    d.ellipse([0,11,6,17], fill=C("c9d4e8"), outline=OUT)      # ladle bowl
    d.ellipse([1,12,5,15], fill=C("8fa2c4"))
    pts(d, [(2,12)], WHITE)
    d.ellipse([4,22,8,26], fill=SKIN, outline=OUT)
    # torso: jacket + mighty belly + apron
    d.ellipse([9,16,30,34], fill=WHITE, outline=OUT)
    d.arc([10,17,30,34], 290, 70, fill=SHADE)
    d.arc([12,18,30,34], 310, 60, fill=SHADE)
    d.polygon([(14,22),(25,22),(27,34),(12,34)], fill=C("eef1f8"), outline=OUT)  # apron
    d.line([13,22,26,22], fill=SHADE2)
    d.rectangle([17,28,22,32], fill=C("dbe3f2"), outline=SHADE2)  # apron pocket
    for y in (19, 21):                                         # jacket buttons
        pts(d, [(17,y),(22,y)], BLACK)
    d.line([19,17,19,22], fill=SHADE2)
    # red neckerchief
    d.polygon([(14,15),(25,15),(23,18),(20,17),(19,20),(17,17),(15,18)], fill=RED, outline=OUT)
    pts(d, [(19,16)], PINK)
    # head: big and furious
    d.ellipse([12,8,27,18], fill=SKIN, outline=OUT)
    d.ellipse([11,12,13,15], fill=SKIN, outline=OUT)           # ears
    d.ellipse([26,12,28,15], fill=SKIN, outline=OUT)
    d.arc([13,9,27,18], 300, 60, fill=SKIN_D)
    pts(d, [(13,15),(14,15),(25,15),(26,15)], C("e8836b"))     # flushed cheeks
    d.line([13,10,17,11], fill=C("3a2a20"), width=2)           # heavy angled brows
    d.line([26,10,22,11], fill=C("3a2a20"), width=2)
    for x in (14, 22):                                          # glaring eyes
        d.rectangle([x,12,x+2,13], fill=WHITE)
        d.rectangle([x+1,12,x+1,13], fill=BLACK)
    d.ellipse([18,12,21,15], fill=C("e89a6b"), outline=SKIN_D) # bulbous nose
    # mustache: two swept wings under the nose, tips curled up
    d.polygon([(19,15),(14,14),(10,15),(9,13),(12,13),(12,15),(15,17),(19,16)],
              fill=C("4a3020"), outline=OUT)
    d.polygon([(20,15),(25,14),(29,15),(30,13),(27,13),(27,15),(24,17),(20,16)],
              fill=C("4a3020"), outline=OUT)
    d.rectangle([18,17,21,18], fill=C("7a2e2e"))                # bared teeth below
    d.rectangle([18,17,21,17], fill=WHITE)
    # tall chef hat
    d.ellipse([11,1,28,8], fill=WHITE, outline=OUT)
    d.ellipse([14,0,25,5], fill=WHITE, outline=OUT)
    d.rectangle([13,6,26,10], fill=WHITE, outline=OUT)
    for x in (16, 19, 22): d.line([x,7,x,9], fill=SHADE)
    d.arc([12,1,28,8], 300, 60, fill=SHADE)
    pts(d, [(15,2),(16,2),(15,3)], C("ffffff"))
    d.line([13,10,26,10], fill=SHADE2)
    return img

# ---------------------------------------------------------------- pickups
def corn():
    img = new(12, 12); d = ImageDraw.Draw(img)
    G, G_D = C("3fa34d"), C("25703a")
    d.ellipse([2,0,9,10], fill=C("ffc61a"), outline=OUT)               # fat cob
    for y in range(1, 10):
        for x in range(3, 9):
            if (x + y) % 2 == 0: d.point((x, y), fill=C("f59e0b"))
            if x >= 8: d.point((x, y), fill=C("e07b00"))
    pts(d, [(3,1),(3,2),(3,3),(4,1)], C("fff3b0"))                      # shine
    d.polygon([(5,11),(0,9),(0,4),(3,6),(4,9)], fill=G, outline=OUT)    # husks peeling
    d.polygon([(6,11),(11,9),(11,4),(8,6),(7,9)], fill=G, outline=OUT)
    d.line([1,6,4,10], fill=G_D); d.line([10,6,7,10], fill=G_D)
    d.polygon([(4,9),(7,9),(6,11),(5,11)], fill=G_D, outline=OUT)
    pts(d, [(5,0),(6,0)], C("c98a3d"))                                  # silk
    return img

def egg():
    # hand-mapped: narrow top, round bottom, clean rim
    rows = ["...XXXX...",
            "..XWWFFX..",
            ".XWWFFFFX.",
            ".XWFFFFSX.",
            "XWFFFFFFSX",
            "XFFFFFFSSX",
            "XFFFFFFSSX",
            "XFFFFFFSSX",
            "XFFFFFFSSX",
            ".XFFFFSSX.",
            ".XXFFSSXX.",
            "..XXXXXX.."]
    pal = {"X": OUT, "F": C("fdf6e3"), "S": C("e0cda4"), "W": WHITE}
    img = new(10, 12); px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal: px[x, y] = pal[ch]
    return img

def feather():
    img = new(14, 14); d = ImageDraw.Draw(img)
    # diagonal boomerang feather, tip top-right
    d.polygon([(2,12),(3,7),(6,3),(10,1),(13,0),(13,3),(10,7),(6,10),(3,12)],
              fill=C("eaf6ff"), outline=OUT)
    d.polygon([(3,12),(6,10),(10,7),(13,3),(12,6),(8,10),(4,12)], fill=C("a8d8f0"))
    d.line([1,13,12,1], fill=C("7fb8dd"))                               # shaft
    for t in range(2, 11, 2):                                           # barbs
        d.line([t,13-t,t-1,10-t], fill=C("c3e2f5"))
        d.line([t+1,12-t,t+3,11-t], fill=C("7fb8dd"))
    pts(d, [(1,13),(2,13)], C("5b93b8"))
    return img

def heart():
    rows = [
        ".XXX....XXX.",
        "XWWRRXXRRDDX",
        "XWWRRRRRRDDX",
        "XWRRRRRRRDDX",
        "XRRRRRRRRDDX",
        ".XRRRRRRDDX.",
        "..XRRRRDDX..",
        "...XRRDDX...",
        "....XRDX....",
        ".....XX.....",
        "............",
        "............",
    ]
    pal = {"X": OUT, "R": C("ef2b4a"), "D": C("b3122f"), "W": C("ffb3c1")}
    img = new(12, 12); px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal: px[x, y] = pal[ch]
    d = ImageDraw.Draw(img); pts(d, [(2,2),(3,2),(2,3)], WHITE)
    return img

# ---------------------------------------------------------------- props
def hay():
    img = new(24, 20); d = ImageDraw.Draw(img)
    S, S_D, S_L = C("d9a441"), C("a87424"), C("ecc26a")
    # 3/4 bale: lit top, front face, shaded end
    d.polygon([(17,8),(21,4),(21,13),(17,17)], fill=C("b9832c"), outline=OUT)
    d.rectangle([2,8,17,17], fill=S, outline=OUT)
    d.polygon([(2,8),(6,4),(21,4),(17,8)], fill=S_L, outline=OUT)
    d.rectangle([3,15,16,17], fill=S_D)
    rnd = random.Random(7)
    px = img.load()
    for _ in range(30):                                                  # straw strokes
        x, y = rnd.randint(3, 19), rnd.randint(5, 16)
        if px[x, y][3] and px[x, y] != OUT:
            d.line([x, y, x+rnd.randint(1,3), y+rnd.choice((-1,0,0))],
                   fill=rnd.choice((S_D, S_L, C("c98f2b"))))
    for x in (6, 13):                                                    # twine over the top
        d.rectangle([x,8,x+1,17], fill=C("6e4520"))
        d.line([x,8,x+4,4], fill=C("6e4520"), width=2)
        d.line([x,8,x,17], fill=C("8a5c2c"))
    for x, y in ((1,18),(4,19),(20,18),(22,19),(11,19)):                # loose straw
        d.line([x,y,x+2,y-1], fill=S_L); d.line([x+1,y,x+3,y], fill=S_D)
    return img

def fence():
    img = new(32, 20); d = ImageDraw.Draw(img)
    W, W_D, W_L = C("8a5a33"), C("5f3c20"), C("b07c48")
    for y in (6, 13):                                                    # rails
        d.rectangle([0,y,31,y+3], fill=W, outline=OUT)
        d.line([0,y+1,31,y+1], fill=W_L); d.line([0,y+3,31,y+3], fill=W_D)
        for x in (5, 12, 20, 27): d.line([x,y+2,x+3,y+2], fill=W_D)
    for x in (2, 14, 26):                                                # posts
        d.polygon([(x,19),(x,3),(x+2,1),(x+4,3),(x+4,19)], fill=W, outline=OUT)
        d.line([x+1,3,x+1,18], fill=W_L); d.line([x+3,3,x+3,18], fill=W_D)
        d.line([x+2,8,x+2,12], fill=W_D)
        pts(d, [(x+2,7),(x+2,14)], C("3a2a20"))                          # nails
        pts(d, [(x+1,2),(x+2,1)], C("c99a63"))
    for x in (1, 9, 18, 24, 30):                                         # grass at base
        d.line([x,19,x-1,16], fill=C("2e6b5e")); d.line([x+1,19,x+2,17], fill=C("3a8570"))
    return img

def tree():
    img = new(32, 40); d = ImageDraw.Draw(img)
    T, T_D = C("5a3d2b"), C("3c281a")
    d.polygon([(13,39),(14,24),(15,20),(17,20),(18,24),(19,39)], fill=T, outline=OUT)
    d.polygon([(13,39),(9,39),(13,35)], fill=T, outline=OUT)            # roots
    d.polygon([(19,39),(23,39),(19,35)], fill=T, outline=OUT)
    d.line([15,24,15,38], fill=C("77543c")); d.line([17,24,18,38], fill=T_D)
    d.line([15,22,9,15], fill=T, width=3); d.line([17,22,24,14], fill=T, width=3)
    d.line([16,20,16,13], fill=T, width=3)
    d.ellipse([14,28,18,33], fill=C("241610"), outline=T_D)             # hollow
    pts(d, [(15,30),(17,30)], C("ffd23f"))                               # who's in there?
    # canopy: layered night-teal clusters, moonlight from the left
    clusters = [(16,10,10),(8,13,7),(24,13,7),(11,5,6),(21,5,6),(16,16,8),(5,18,5),(27,18,5)]
    for cx, cy, r in clusters:
        d.ellipse([cx-r,cy-r+2,cx+r,cy+r-1], fill=C("173f3a"))
    for cx, cy, r in clusters:
        d.ellipse([cx-r+1,cy-r+2,cx+r-2,cy+r-3], fill=C("1f554c"))
    rnd = random.Random(11)
    px = img.load()
    for _ in range(190):                                                 # leaf dabs
        cx, cy, r = rnd.choice(clusters)
        x, y = cx+rnd.randint(-r+1, r-1), cy+rnd.randint(-r+3, r-2)
        if 0 <= x < 32 and 0 <= y < 40 and px[x, y][3]:
            d.point((x, y), fill=C("2e7a68") if x < 17 else C("14332f"))
    for _ in range(38):                                                  # moonlit rims
        cx, cy, r = rnd.choice(clusters)
        x, y = cx-rnd.randint(0, r-1), cy-rnd.randint(0, r-3)
        if 0 <= x < 32 and 0 <= y < 40 and px[x, y][3]:
            d.point((x, y), fill=C("4fae97"))
    pts(d, [(9,12),(20,8),(25,16),(13,18),(6,17)], C("c94f5e"))          # night apples
    return img

def barn():
    img = new(64, 55); d = ImageDraw.Draw(img)
    R, R_D, R_L = C("a83232"), C("74202a"), C("c44a42")
    TRIM = C("f0e6d2"); ROOF, ROOF_L = C("3b3355"), C("574b7a")
    # silo behind, right
    d.rectangle([50,14,61,53], fill=C("7d87a3"), outline=OUT)
    d.polygon([(49,14),(55,6),(62,14)], fill=ROOF, outline=OUT)
    d.line([52,14,52,53], fill=C("a9b4cc")); d.line([59,14,59,53], fill=C("59627e"))
    for y in (22, 30, 38, 46): d.line([50,y,61,y], fill=C("59627e"))
    # main body
    d.rectangle([6,20,47,53], fill=R, outline=OUT)
    for x in range(9, 47, 4): d.line([x,21,x,52], fill=R_D)             # planks
    d.rectangle([6,20,9,53], fill=R_L)
    d.rectangle([43,20,47,53], fill=R_D)
    # gambrel gable + roof
    d.polygon([(6,21),(10,10),(17,6),(36,6),(43,10),(47,21)], fill=R, outline=OUT)
    for x in range(13, 42, 4): d.line([x,9,x,20], fill=R_D)
    d.polygon([(3,22),(8,9),(16,3),(37,3),(45,9),(50,22),(46,22),(42,11),(36,7),
               (17,7),(11,11),(7,22)], fill=ROOF, outline=OUT)
    d.line([8,9,16,3], fill=ROOF_L, width=2); d.line([16,3,37,3], fill=ROOF_L, width=2)
    d.line([3,22,8,9], fill=ROOF_L)
    # weathervane: a tiny rooster, of course
    d.line([26,3,26,0], fill=C("d9b45b"))
    pts(d, [(24,0),(25,0),(26,0),(27,1),(28,0),(25,1),(23,1)], C("d9b45b"))
    # hayloft door with warm light spilling out
    d.rectangle([21,9,32,19], fill=TRIM, outline=OUT)
    d.rectangle([22,10,31,18], fill=C("5c2e1e"))
    d.rectangle([23,11,30,17], fill=C("ffb84d"))
    d.line([26,10,26,18], fill=C("5c2e1e"), width=2)
    d.line([22,14,31,14], fill=C("5c2e1e"))
    pts(d, [(24,12),(25,12),(28,15)], C("ffe3a3"))
    d.polygon([(24,19),(29,19),(27,23),(26,23)], fill=C("8a5a33"), outline=OUT)  # hoist beam
    # big doors, white X braces
    d.rectangle([17,30,36,53], fill=TRIM, outline=OUT)
    d.rectangle([18,31,35,53], fill=C("8c2b2b"))
    for x in range(20, 35, 3): d.line([x,31,x,52], fill=R_D)
    d.line([26,31,26,53], fill=OUT, width=2)
    for x0, x1 in ((18,25),(28,35)):
        d.line([x0,32,x1,52], fill=TRIM, width=2); d.line([x0,52,x1,32], fill=TRIM, width=2)
        d.rectangle([x0,31,x1,32], fill=TRIM); d.rectangle([x0,51,x1,52], fill=TRIM)
    pts(d, [(25,42),(28,42)], C("2b2135"))
    # side windows, one lit
    for x, lit in ((9, True), (40, False)):
        d.rectangle([x,26,x+5,33], fill=TRIM, outline=OUT)
        d.rectangle([x+1,27,x+4,32], fill=C("ffb84d") if lit else C("232a4a"))
        d.line([x+2,27,x+2,32], fill=C("5c2e1e")); d.line([x+1,29,x+4,29], fill=C("5c2e1e"))
    d.rectangle([6,51,47,53], fill=C("4c4a63"))                          # stone footing
    for x in range(8, 47, 6): d.line([x,51,x,53], fill=C("33314a"))
    return img

# ---------------------------------------------------------------- ground
def ground():
    """64x64 native, seamless: every detail is drawn at all 9 wrap offsets."""
    S = 64; img = Image.new("RGBA", (S, S), C("1a3238")); d = ImageDraw.Draw(img)
    rnd = random.Random(42)
    def wrapped(fn):
        for ox in (-S, 0, S):
            for oy in (-S, 0, S): fn(ox, oy)
    for _ in range(26):                                                  # soft tonal patches
        x, y, r = rnd.randint(0, S), rnd.randint(0, S), rnd.randint(5, 11)
        col = rnd.choice((C("1c383c"), C("182e36"), C("1d3a3a"), C("162b34")))
        wrapped(lambda ox, oy, x=x, y=y, r=r, col=col:
                d.ellipse([x-r+ox, y-r//2+oy, x+r+ox, y+r//2+oy], fill=col))
    for _ in range(4):                                                   # worn dirt scuffs
        x, y = rnd.randint(0, S), rnd.randint(0, S)
        wrapped(lambda ox, oy, x=x, y=y:
                d.ellipse([x+ox, y+oy, x+5+ox, y+2+oy], fill=C("24333a")))
    for _ in range(58):                                                 # grass tufts
        x, y = rnd.randint(0, S-1), rnd.randint(0, S-1)
        col = rnd.choice((C("23463f"), C("274c44"), C("1f403c"), C("2a5247")))
        def tuft(ox, oy, x=x, y=y, col=col):
            d.line([x+ox, y+oy, x-1+ox, y-2+oy], fill=col)
            d.line([x+1+ox, y+oy, x+1+ox, y-3+oy], fill=col)
            d.line([x+2+ox, y+oy, x+3+ox, y-2+oy], fill=col)
        wrapped(tuft)
    for _ in range(8):                                                   # pebbles
        x, y = rnd.randint(0, S-1), rnd.randint(0, S-1)
        def peb(ox, oy, x=x, y=y):
            d.ellipse([x+ox, y+oy, x+2+ox, y+1+oy], fill=C("3d4a5e"))
            d.point((x+ox, y+oy), fill=C("5a6c85"))
        wrapped(peb)
    for _ in range(5):                                                   # pale night flowers
        x, y = rnd.randint(0, S-1), rnd.randint(0, S-1)
        col = rnd.choice((C("5d6d94"), C("6f5f8a"), C("55707e")))
        def fl(ox, oy, x=x, y=y, col=col):
            pts(d, [(x+ox,y-1+oy),(x-1+ox,y+oy),(x+1+ox,y+oy),(x+ox,y+1+oy)], col)
            d.point((x+ox, y+oy), fill=C("a08c58"))
        wrapped(fl)
    return img

# ---------------------------------------------------------------- scenes
def silhouette(img, color):
    out = new(*img.size); px, op = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            if px[x, y][3]: op[x, y] = color
    return out

def sky(d, w, horizon, top=(13,16,48), low=(46,58,105)):
    for y in range(horizon):
        t = y / max(horizon-1, 1)
        band = int(t*14)/14                                              # chunky bands
        col = tuple(int(top[i] + (low[i]-top[i])*band) for i in range(3)) + (255,)
        d.line([0, y, w, y], fill=col)
    rnd = random.Random(5)
    for _ in range(w*horizon//260):
        x, y = rnd.randint(0, w-1), rnd.randint(0, horizon-14)
        c = rnd.choice((C("ffffff"), C("cdd8ff"), C("8fa2d8"), C("ffe9b0")))
        d.point((x, y), fill=c)
        if rnd.random() < .18:
            pts(d, [(x-1,y),(x+1,y),(x,y-1),(x,y+1)], C("7d90c4"))

def moon(d, cx, cy, r):
    d.ellipse([cx-r-4, cy-r-4, cx+r+4, cy+r+4], fill=C("3a4478"))       # halo
    d.ellipse([cx-r-2, cy-r-2, cx+r+2, cy+r+2], fill=C("5a669c"))
    d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=C("f7ecc8"))
    d.ellipse([cx-r+3, cy-r+2, cx+r-6, cy+r-8], fill=C("fdf6da"))
    rnd = random.Random(3)
    for _ in range(r//2):
        a, rr = rnd.uniform(0, 6.28), rnd.uniform(0, r-5)
        x, y, s = cx+int(rr*math.cos(a)), cy+int(rr*math.sin(a)), rnd.randint(1, 3)
        d.ellipse([x, y, x+s, y+s-1], fill=C("e3d3a4"))
        d.arc([x, y, x+s, y+s-1], 90, 270, fill=C("cdb87f"))

def dimmed(img, f=0.42, tint=(38, 44, 92)):
    """Sprite pushed into night shadow but still recognisable (not a blob)."""
    out = new(*img.size); px, op = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a: op[x, y] = tuple(int(c*f + t*(1-f)*0.55) for c, t in zip((r,g,b), tint)) + (a,)
    return out

def paste(base, sprite, x, y, s=1, flip=False):
    sp = outline(sprite)
    if flip: sp = sp.transpose(Image.FLIP_LEFT_RIGHT)
    if s != 1: sp = sp.resize((sp.width*s, sp.height*s), Image.NEAREST)
    base.alpha_composite(sp, (x, y))
    return sp.size

def intro():
    """195x422 native -> 780x1688. Title space up top, hero low, button room below."""
    W, H, HZ = 195, 422, 262
    img = Image.new("RGBA", (W, H), C("141c2e")); d = ImageDraw.Draw(img)
    sky(d, W, HZ)
    moon(d, 158, 52, 30)
    # drifting clouds (kept clear of the title zone's centre)
    for cx, cy, s in ((28,66,1),(178,118,1),(18,150,1),(150,176,1)):
        for dx, dy, r in ((0,0,14),(-13,3,9),(13,3,10),(4,-4,9)):
            d.ellipse([cx+dx-r, cy+dy-r//2, cx+dx+r, cy+dy+r//2], fill=C("252e57"))
        d.ellipse([cx-12, cy-6, cx+10, cy+1], fill=C("313b6b"))
    # distant hills + pine line
    d.polygon([(0,HZ),(0,232),(38,218),(78,230),(118,214),(160,228),(195,220),(195,HZ)],
              fill=C("1b2a44"))
    rnd = random.Random(9)
    for x in range(-4, W, 7):
        h = rnd.randint(14, 26); y = 240 + int(6*math.sin(x/23))
        d.polygon([(x,y),(x+4,y-h),(x+8,y)], fill=C("152238"))
        d.polygon([(x+1,y-h//2),(x+4,y-h-5),(x+7,y-h//2)], fill=C("152238"))
    # field
    for y in range(238, H):
        t = (y-238)/(H-238); band = int(t*10)/10
        col = tuple(int(a+(b-a)*band) for a, b in zip((24,52,54), (13,30,36))) + (255,)
        d.line([0, y, W, y], fill=col)
    d.polygon([(78,H),(96,262),(106,262),(140,H)], fill=C("2e3348"))     # dirt path
    d.polygon([(88,H),(99,262),(103,262),(122,H)], fill=C("383e56"))
    g = ground()
    for y in range(252, H, 64):                                          # grass texture, dimmed
        for x in range(0, W, 64):
            tile = g.copy(); tile.putalpha(46); img.alpha_composite(tile, (x, y))
    d = ImageDraw.Draw(img)
    # farm set: barn left, silo included; tree right; fences running off-frame
    paste(img, barn(), 2, 168, s=2)
    paste(img, tree(), 138, 158, s=2)
    paste(img, tree(), -14, 196, s=1)
    for x in (-6, 26): paste(img, fence(), x, 252, s=1)
    for x in (140, 172): paste(img, fence(), x, 252, s=1)
    paste(img, hay(), 150, 282, s=1)
    paste(img, hay(), 8, 292, s=1)
    # warm window glow on the field
    glow = new(W, H); gd = ImageDraw.Draw(glow)
    gd.ellipse([30, 268, 92, 292], fill=(255, 184, 77, 42))
    img.alpha_composite(glow)
    # the horde closing in: silhouettes with glowing eyes
    DARK = C("1a2145")
    for sprite, x, y, s, fl, eye in (
            (fox(), 6, 262, 1, False, C("7dff9a")), (fox(), 166, 268, 1, True, C("7dff9a")),
            (raccoon(), 132, 258, 1, True, C("ffd23f")), (rat(), 46, 276, 1, False, C("ff5566")),
            (fox(), 96, 250, 1, False, C("7dff9a"))):
        sil = outline(dimmed(sprite), C("2c3768"))
        if fl: sil = sil.transpose(Image.FLIP_LEFT_RIGHT)
        img.alpha_composite(sil.resize((sil.width*s, sil.height*s), Image.NEAREST), (x, y))
        d = ImageDraw.Draw(img)
        ex = x + (sil.width*s)//2
        pts(d, [(ex-4, y+8*s), (ex+3, y+8*s)], eye)
    for x, y, f in ((30,120,1),(64,96,2),(120,132,1),(86,160,2),(160,150,2),(14,186,2)):
        sil = outline(silhouette(bat(f), C("1d1740")), C("4a3f7d"))
        img.alpha_composite(sil, (x, y))
        d = ImageDraw.Draw(img)
        pts(d, [(x+8, y+9), (x+13, y+9)], C("ff3355"))
    # fireflies
    rnd = random.Random(21)
    for _ in range(26):
        x, y = rnd.randint(2, W-3), rnd.randint(250, H-30)
        d.point((x, y), fill=C("d8f79a"))
    # HERO: big, low-centre, chick at his side, corn at his feet
    sh = new(W, H); sd = ImageDraw.Draw(sh)
    sd.ellipse([50, 368, 146, 384], fill=(5, 8, 18, 110))
    img.alpha_composite(sh)
    paste(img, chicken(1), 36, 252, s=5)                                # 120 wide, feet ~372
    paste(img, chick(), 146, 336, s=2)
    paste(img, corn(), 22, 356, s=2)
    paste(img, egg(), 168, 366, s=1)
    return img

def icon():
    """128 native -> 1024. Hero bust against the full moon."""
    S = 128
    img = Image.new("RGBA", (S, S), C("141c3e")); d = ImageDraw.Draw(img)
    sky(d, S, 104, top=(11,13,42), low=(52,62,118))
    moon(d, 64, 56, 44)
    d.polygon([(0,128),(0,106),(26,98),(52,104),(82,97),(108,103),(128,99),(128,128)],
              fill=C("14263a"))
    for x in range(-2, S, 9):                                            # pine fringe
        h = 10 + (x*7 % 9); y = 108
        d.polygon([(x,y),(x+4,y-h),(x+8,y)], fill=C("101d30"))
    d.rectangle([0,112,S,S], fill=C("17302f"))
    for x, y, f in ((4,10,1),(102,16,2)):
        img.alpha_composite(silhouette(outline(bat(f)), C("171233")), (x, y))
    sh = new(S, S); ImageDraw.Draw(sh).ellipse([30,116,100,126], fill=(5,8,18,150))
    img.alpha_composite(sh)
    paste(img, chicken(1), 16, 22, s=4)                                  # 96 of 128: fills frame
    return img

# ---------------------------------------------------------------- build
SPRITES = {
    "chicken1": lambda: chicken(1), "chicken2": lambda: chicken(2),
    "chick": chick, "fox": fox, "rat": rat, "raccoon": raccoon,
    "bat1": lambda: bat(1), "bat2": lambda: bat(2), "chef": chef,
    "corn": corn, "egg": egg, "feather": feather, "heart": heart,
    "hay": hay, "fence": fence, "tree": tree, "barn": barn,
}

def save_asset(name, img):
    folder = os.path.join(XC, f"{name}.imageset"); os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{name}.png")
    img.save(path, optimize=True)
    json.dump({"images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "1x"}],
               "info": {"author": "xcode", "version": 1}},
              open(os.path.join(folder, "Contents.json"), "w"), indent=2)
    return path

def main():
    os.makedirs(XC, exist_ok=True); os.makedirs(B64, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}},
              open(os.path.join(XC, "Contents.json"), "w"), indent=2)
    built = {}
    for name, fn in SPRITES.items():
        built[name] = finish(fn(), 4)
    built["ground"] = ground().resize((256, 256), Image.NEAREST)
    built["intro"] = intro().resize((780, 1688), Image.NEAREST)
    paths = {n: save_asset(n, im) for n, im in built.items()}

    ic = icon().resize((1024, 1024), Image.NEAREST).convert("RGB")
    folder = os.path.join(XC, "AppIcon.appiconset"); os.makedirs(folder, exist_ok=True)
    ic.save(os.path.join(folder, "icon-1024.png"), optimize=True)
    json.dump({"images": [{"filename": "icon-1024.png", "idiom": "universal",
                           "platform": "ios", "size": "1024x1024"}],
               "info": {"author": "xcode", "version": 1}},
              open(os.path.join(folder, "Contents.json"), "w"), indent=2)
    paths["icon-1024"] = os.path.join(folder, "icon-1024.png")
    built["icon-1024"] = ic

    for name, path in paths.items():
        data = base64.b64encode(open(path, "rb").read()).decode()
        open(os.path.join(B64, f"{name}.png.b64"), "w").write(data + "\n")

    # contact sheet on a night backdrop (ground shown 2x2 to prove the tiling)
    sheet = Image.new("RGBA", (1340, 1080), C("101a2a")); d = ImageDraw.Draw(sheet)
    try: font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
    except Exception: font = ImageFont.load_default()
    def cell(name, x, y, h, img=None):
        im = img if img is not None else built[name]
        sheet.alpha_composite(im.convert("RGBA"), (x, y))
        d.text((x, y+h+4), f"{name} {built[name].width}x{built[name].height}",
               fill=C("cdd8ff"), font=font)
    row = ["chicken1","chicken2","chick","fox","rat","raccoon","bat1","bat2"]
    x = 20
    for n in row: cell(n, x, 30, 96); x += 150
    cell("chef", 20, 180, 160)
    x = 230
    for n in ("corn","egg","feather","heart","hay","fence"):
        cell(n, x, 200, 90); x += 145
    cell("tree", 20, 400, 160); cell("barn", 200, 340, 220)
    tiles = Image.new("RGBA", (256, 256))
    for ty in (0, 128):
        for tx in (0, 128):
            tiles.alpha_composite(built["ground"].resize((128,128), Image.NEAREST), (tx, ty))
    cell("ground", 520, 340, 256, img=tiles)
    d.text((520, 622), "(shown tiled 2x2 at 50%)", fill=C("7d90c4"), font=font)
    # gameplay mock: sprites at real scale on the real ground
    mock = Image.new("RGBA", (512, 320))
    for ty in (0, 256):
        for tx in (0, 256): mock.alpha_composite(built["ground"], (tx, ty))
    for n, mx, my in (("barn",300,-40),("tree",10,0),("fence",0,240),("hay",400,230),
                      ("chicken1",215,130),("chick",300,190),("fox",110,120),
                      ("raccoon",330,110),("rat",160,220),("bat1",270,40),
                      ("corn",200,240),("corn",250,260),("heart",360,250),
                      ("egg",180,90),("feather",320,170)):
        mock.alpha_composite(built[n], (mx, my))
    sheet.alpha_composite(mock, (20, 680))
    d.text((20, 652), "gameplay mock — real scale on real ground", fill=C("cdd8ff"), font=font)
    sheet.alpha_composite(built["intro"].resize((195, 422), Image.NEAREST), (1100, 180))
    d.text((1100, 606), "intro 780x1688", fill=C("cdd8ff"), font=font)
    sheet.alpha_composite(ic.resize((220, 220), Image.NEAREST).convert("RGBA"), (860, 660))
    sheet.alpha_composite(ic.resize((60, 60), Image.NEAREST).convert("RGBA"), (1110, 660))
    d.text((860, 886), "icon 1024 (+60px legibility)", fill=C("cdd8ff"), font=font)
    sheet.convert("RGB").save(os.path.join(ROOT, "art-contact-sheet.png"))
    for n, im in built.items():
        print(f"{n:12s} {im.width}x{im.height}  {os.path.getsize(paths[n])//1024} KB")

if __name__ == "__main__":
    main()
