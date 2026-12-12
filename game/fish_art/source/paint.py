"""Paint both flanks in one small UV island. x runs from snout to tail."""
from functools import cache

import numpy as np
from numpy import sin, cos, pi


@cache
def rgb(code):
    return np.array(tuple(bytes.fromhex(code)), dtype=float)


def blend(a, b, fraction):
    return a + (b - a) * np.clip(fraction, 0, 1)


def paint(name, palette):
    back, side, belly, fin, trim, flash = map(rgb, palette)
    ink, milk = rgb("202039"), rgb("fff9de")
    v, x = np.mgrid[0:120, 0:256]
    x, y = (x + .5) / 256, cos((v + .5) * pi / 120)
    color = blend(side, back, ((y - .05) * 1.12)[..., None])
    color = blend(color, belly, ((-.26 - y + .08*sin(x*7))*2.1)[..., None])

    def lay(mask, pigment, opacity=1.0):
        color[mask] = blend(color[mask], pigment, opacity)

    def dot(cx, cy, rx, ry, pigment, opacity=1):
        lay(((x-cx)/rx)**2 + ((y-cy)/ry)**2 < 1, pigment, opacity)

    def band(center, half, pigment):
        lay(abs(x-center) < half, pigment)

    def spots(start, spacing, pigment, size=1):
        for row in range(3):
            for i, cx in enumerate(np.arange(start + (row % 2)*spacing*.48, .95, spacing)):
                k = (.79 + .21*cos(row*7 + i*13))*size
                dot(cx, .63 - row*.39 + .065*sin(i*4), .028*k, .099*k, pigment)

    if name in ("Clownfish", "ZebraClownFish"):
        for cx, w in ((.315, .05), (.604, .074), (.895, .038)):
            bow = (.077 if cx == .604 else .035)*cos(3.7*y)
            stripe = cx - bow - .022*y
            band(stripe, w+.023, ink)
            band(stripe, w, milk)
        if name == "ZebraClownFish":
            lay(x < .085, trim)
            band(.76 + .018*sin(y*6), .019, milk)
    elif name in ("Goldfish", "BlueGoldfish"):
        lay(y < -.58+.075*sin(12*x), milk, .8)
        for i in range(4):
            cx = .385 + i*.126
            dot(cx, .52+.13*sin(i*2), .053, .16, trim, .72)
            dot(cx+.04, .18, .046, .135, flash, .85)
            dot(cx+.085, .43, .028, .095, milk)
        if name == "BlueGoldfish":
            lay((x > .3) & (y > .7 + .1*sin(x*21)), flash, .8)
    elif name in ("ButterflyFish", "MoorishIdol"):
        lay(y < -.6, milk)
        for center in (.185 - .067*y, .535 - .048*y + .065*cos(y*3)):
            band(center, .104, milk)
            band(center, .069, ink)
        if name == "ButterflyFish":
            dot(.774, .32, .089, .29, milk)
            dot(.774, .32, .069, .222, ink)
        else:
            band(.84-.054*y, .079, ink)
            lay((x < .13) & (y < .2), trim)
    elif name == "BlueTang":
        lay((x > .21) & (y > .565-.77*x + .16*cos(x*9)), ink)
        dot(.505, .4, .139, .218, side)
        lay((x > .71) & (abs(y) < (x-.71)*3.85), trim)
    elif name in ("Tang", "YellowTang"):
        for i in range(5):
            c = .337+i*.124 + .048*cos(y*3)
            lay((abs(x-c) < .034) & (y > -.35 + .28*sin(11*x)), fin, .65)
        dot(.84, -.11, .084, .093, milk)
        if name == "Tang":
            band(.17 + .04*y, .043, back)
    elif name in ("CardinalFish", "Tetra"):
        lay(abs(y-.18-.12*sin(6*x)) < .162, flash)
        lay(abs(y+.122-.12*sin(6*x)) < .14, ink)
        lay((x > .49) & (y < -.23), fin)
        if name == "CardinalFish":
            band(.4-.041*y, .053, ink)
            band(.79-.02*y, .04, ink)
            spots(.49, .126, milk, .6)
    elif name in ("Koi", "FlowerHorn"):
        for i in range(6):
            cx = .109 + i*.156
            dot(cx, .82*cos(12*cx), .091, .59, fin if i % 3 else back)
        if name == "Koi":
            dot(.127, .81, .092, .42, fin)
            dot(.36, .44, .08, .34, ink)
        else:
            for i in range(5):
                dot(.38+.114*i, .08*sin(i*2), .05, .17, ink)
            spots(.28, .123, flash, .66)
    elif name == "MandarinFish":
        curl = 10*x + 1.15*cos(5*y+9*x) + 1.9*y
        lay(sin(curl*2) > -.55, ink)
        lay(sin(curl*2) > -.2, flash)
        lay(sin(curl*2) > .32, fin)
        for cx, cy in ((.32,.56), (.59,-.12), (.81,.37)):
            dot(cx, cy, .062, .235, flash)
            dot(cx, cy, .038, .147, ink)
    elif name in ("Lionfish", "BlackLionFish", "ArmoredCatfish"):
        for i in range(7):
            c = .259 + .112*i + .042*sin(3.2*y + i*.44)
            band(c, .027 if i % 2 else .04, trim)
            band(c+.006, .015, back)
        lay(y < -.73, belly, .7)
    elif name == "ParrotFish":
        for i in range(4):
            cx = .37 + i*.16
            for j in range(3):
                dx = cx + (j % 2)*.08
                dot(dx, .56-j*.47, .073, .221, back)
                dot(dx+.01, .583-j*.47, .06, .185, flash if j == 0 else trim)
        lay((x < .29) & (abs(y+.035+.25*cos(x*23)) < .103), fin)
        lay(x < .065, milk)
    elif name in ("Shark", "GoblinShark", "Tuna", "Swordfish"):
        lay(y < -.08-.27*sin(x*5), belly)
        if name in ("Shark", "GoblinShark"):
            for i in range(3):
                dot(.313+.044*i+.017*sin(y*5), .006, .011, .235-i*.034, ink)
        else:
            lay(abs(y-.165-.154*sin(x*6)) < .059, trim)
            for i in range(6):
                dot(.425+i*.081, .8, .024, .33, back)
    elif name in ("CoralGrouper", "Puffer", "Cowfish", "Flatfish", "Turbot", "Sunfish"):
        if name == "Puffer":
            lay(y < -.036+.11*sin(7*x), milk)
        if name == "Turbot":
            for i in range(5):
                band(.35+i*.126 + .038*cos(4*y), .038, back)
        spots(.315, .151, flash, 1.47 if name in ("Puffer", "Cowfish") else 1.08)
        if name in ("CoralGrouper", "Flatfish"):
            spots(.315, .151, back, .48)
    elif name in ("Betta", "RoyalGramma"):
        border = .56-.18*y + .02*cos(y*17)
        lay(x > border, fin)
        lay(abs(x-border) < .075, trim, .52)
        dot(.39, .72, .044, .147, ink)
        spots(.29, .135, flash, .8)
    elif name == "Humphead":
        for i in range(6):
            band(.34 + .112*i+.036*cos(4*y), .014, flash)
        lay((abs(y - .18 + .26*sin(x*8)) < .077) & (x < .37), ink)
    elif name == "Blobfish":
        dot(.54, .83, .28, .31, milk, .5)
    else:
        spots(.31, .121, flash, .78)
        if name == "Piranha":
            lay(y < -.23+.1*cos(10*x), fin)
        if name == "Anglerfish":
            lay(y > .85, fin)

    # A warm cheek and a little painted glint on the shoulder.
    if name in ("Flatfish", "Turbot"):
        for sign in (-1,1):
            dot(.21, sign*.81, .036, .077, rgb("ff9a85"), .89)
    else:
        dot(.21, -.203, .057, .099, rgb("ff8478"), .84)
        dot(.194, -.18, .017, .03, milk, .84)
    dot(.322, .864, .078, .053, milk, .65)
    dot(.436, .862, .018, .043, milk, .82)
    texture = np.full((128, 256, 3), 255, dtype=np.uint8)
    texture[:120] = np.rint(color)
    return texture
