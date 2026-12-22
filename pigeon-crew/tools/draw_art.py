"""Draws the 2D art of the game: icon atlases and seamless textures -> assets/art/*.png
Every icon is a vector drawing in a 100 x 100 box: gradient fills, one thick dark outline around everything, white gloss."""
import json, math, os, re, sys
import numpy as np
import resvg_py
from PIL import Image, ImageFilter
from io import BytesIO
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'art')
os.makedirs(OUT, exist_ok=True)

INK = '#2c1657'
GOLD, ORANGE, RED, PINK, PURPLE, BLUE, CYAN, GREEN = '#ffcf2e', '#ff9330', '#ff4b61', '#ff72b6', '#a561ff', '#3f9bff', '#4fe0ff', '#4fd862'
WHITE, CREAM, CRUST, BROWN, GREY, STEEL, SKIN = '#ffffff', '#ffe9b0', '#e8964a', '#a65d33', '#8ea0c8', '#c9d6ee', '#ffd0a0'

def hx(c): return [int(c[i:i + 2], 16) for i in (1, 3, 5)]
def mix(a, b, t): return '#%02x%02x%02x' % tuple(round(x + (y - x) * t) for x, y in zip(hx(a), hx(b)))

class Pic:
    def __init__(s): s.base, s.top, s.defs, s.n = [], [], [], 0
    def add(s, tag, color, tf='', line=True):
        s.n += 1; g = f'g{s.n}'
        s.defs.append(f'<linearGradient id="{g}" x1="0" y1="0" x2="0.25" y2="1"><stop offset="0" stop-color="{mix(color, "#ffffff", .38)}"/><stop offset=".45" stop-color="{color}"/><stop offset="1" stop-color="{mix(color, "#7a2a90", .22)}"/></linearGradient>')
        t = f' transform="{tf}"' if tf else ''
        if line: s.base.append(f'<{tag}{t} fill="{INK}" stroke="{INK}" stroke-width="9" stroke-linejoin="round" stroke-linecap="round"/>')
        s.top.append(f'<{tag}{t} fill="url(#{g})" stroke="{mix(color, INK, .72)}" stroke-width="{2.4 if line else 0}" stroke-linejoin="round"/>')
        return s
    def path(s, d, c, tf='', line=True): return s.add(f'path d="{d}"', c, tf, line)
    def circ(s, x, y, r, c, line=True): return s.add(f'circle cx="{x}" cy="{y}" r="{r}"', c, '', line)
    def oval(s, x, y, rx, ry, c, rot=0, line=True): return s.add(f'ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}"', c, f'rotate({rot} {x} {y})', line)
    def box(s, x, y, w, h, r, c, rot=0, line=True): return s.add(f'rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"', c, f'rotate({rot} {x + w / 2} {y + h / 2})', line)
    def raw(s, t): s.top.append(t); return s
    def gloss(s, x, y, rx, ry, rot=0, a=.62): return s.raw(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({rot} {x} {y})" fill="#fff" opacity="{a}"/>')
    def dot(s, x, y, r, c, a=1): return s.raw(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}" opacity="{a}"/>')
    def stroke(s, d, c, w):  # a fat line with its own outline
        s.base.append(f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w + 9}" stroke-linecap="round" stroke-linejoin="round"/>')
        s.top.append(f'<path d="{d}" fill="none" stroke="{mix(c, INK, .6)}" stroke-width="{w + 2}" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
        return s
    def thin(s, d, c, w, a=1): return s.raw(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" opacity="{a}"/>')
    def group(s, other, tf):
        for l, o in ((s.base, other.base), (s.top, other.top)): l.append(f'<g transform="{tf}">{"".join(o)}</g>')
        for i, d in enumerate(other.defs): pass
        # unique gradient names
        s.n += 100; k = f'h{s.n}_'
        s.defs += [d.replace('id="', f'id="{k}') for d in other.defs]
        for l in (s.base, s.top): l[-1] = re.sub(r'url\(#', f'url(#{k}', l[-1])
        return s
    def svg(s): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4.5 -4 109 109"><defs>{"".join(s.defs)}</defs><g transform="translate(0 2.6)" opacity=".3">{"".join(s.base)}</g>{"".join(s.base)}{"".join(s.top)}</svg>'

def star(cx, cy, r, k=.48, n=5, rot=-90):
    return 'M' + 'L'.join(f'{cx + (r if i % 2 == 0 else r * k) * math.cos(math.radians(rot + 180 / n * i)):.2f} {cy + (r if i % 2 == 0 else r * k) * math.sin(math.radians(rot + 180 / n * i)):.2f}' for i in range(2 * n)) + 'Z'

# ------------------------------------------------------------------ building blocks
def bird(c=BLUE, wing=None, belly=None, mood='happy'):
    p = Pic(); wing = wing or mix(c, INK, .2)
    p.path('M22 92 C12 60 22 14 50 12 C78 14 88 60 78 92 Z', c)
    p.oval(50, 80, 20, 16, belly or mix(c, '#ffffff', .65), 0, False)
    for x in (35, 65):
        p.circ(x, 42, 12.5, WHITE); p.dot(x + (3 if x < 50 else -3), 44, 7.4, INK); p.dot(x + (5 if x < 50 else -1), 40.5, 2.7, '#fff')
        if mood == 'angry': p.thin(f'M{x - 12} {26 if x < 50 else 33} L{x + 12} {33 if x < 50 else 26}', INK, 5)
        if mood == 'tired': p.path(f'M{x - 12} 42 A12 12 0 0 1 {x + 12} 42 Z', mix(c, INK, .12), '', False); p.thin(f'M{x - 12} 42 L{x + 12} 42', INK, 2.5)
    p.path('M40 54 Q50 47 60 54 Q55 68 50 69 Q45 68 40 54Z', ORANGE)
    p.dot(24, 58, 5, '#ff8fc0', .8).dot(76, 58, 5, '#ff8fc0', .8)
    p.path('M22 92 C12 84 13 66 20 62 C30 66 33 82 30 92Z', wing).path('M78 92 C88 84 87 66 80 62 C70 66 67 82 70 92Z', wing)
    return p.gloss(40, 20, 9, 4, -18)
def loaf(k=1):
    p = Pic().path('M8 62 C4 40 24 26 50 26 C76 26 96 40 92 62 C90 78 76 80 50 80 C24 80 10 78 8 62Z', CRUST)
    for x in (29, 50, 71): p.path(f'M{x - 7} 34 Q{x + 8} 44 {x + 2} 60 Q{x - 9} 52 {x - 7} 34Z', CREAM, '', False)
    return p.gloss(30, 34, 13, 3.6, -16)
def coin(c=GOLD): return Pic().circ(50, 50, 38, c).raw(f'<circle cx="50" cy="50" r="28" fill="none" stroke="{mix(c, INK, .35)}" stroke-width="4"/>').gloss(36, 24, 11, 5, -35)
def shield(c): return Pic().path('M50 8 C64 18 78 20 88 20 C90 54 78 80 50 94 C22 80 10 54 12 20 C22 20 36 18 50 8Z', WHITE).path('M50 20 C60 27 70 30 78 30 C78 54 69 73 50 83 C31 73 22 54 22 30 C30 30 40 27 50 20Z', c, '', False).gloss(34, 40, 5, 13, 8, .5)
def crate(c=RED, mark='?'):
    p = Pic().path('M10 44 L90 44 L84 90 L16 90Z', c).path('M6 28 L94 28 L94 46 L6 46Z', mix(c, '#ffffff', .22)).box(43, 28, 14, 62, 1, GOLD)
    p.path('M50 28 C34 6 14 12 24 24 C30 30 42 29 50 28Z', GOLD).path('M50 28 C66 6 86 12 76 24 C70 30 58 29 50 28Z', GOLD)
    return p.gloss(22, 33, 9, 2.4)
def arrow_ring(c): return Pic().stroke('M76 34 A31 31 0 1 0 81 56', c, 13).path('M62 36 L92 42 L88 12Z', c)
def baguette(c=CRUST, cut=CREAM):
    p = Pic().add('rect x="4" y="36" width="92" height="28" rx="14"', c, 'rotate(-42 50 50)')
    for i in range(4): p.add(f'path d="M{16 + i * 20} 40 Q{30 + i * 20} 44 {24 + i * 20} 58 Q{14 + i * 20} 54 {16 + i * 20} 40Z"', cut, 'rotate(-42 50 50)', False)
    return p.raw('<rect x="14" y="39" width="60" height="4" rx="2" fill="#fff" opacity=".45" transform="rotate(-42 50 50)"/>')
def toaster(angry=False):
    p = Pic().path('M28 40 C18 22 30 10 40 16 C46 10 60 10 62 16 C74 10 82 24 72 40Z', CRUST).path('M34 40 C28 26 36 18 42 22 C48 18 56 18 60 22 C68 18 72 28 66 40Z', CREAM, '', False)
    p.box(10, 36, 80, 50, 18, '#9fb0d8' if angry else PINK).box(10, 70, 80, 9, 0, RED if angry else CREAM, 0, False)
    for x in (35, 65):
        p.circ(x, 55, 8.5, '#ffdf3a' if angry else WHITE); p.dot(x, 56, 5, RED if angry else INK)
        if angry: p.thin(f'M{x - 10} {42 if x < 50 else 49} L{x + 10} {49 if x < 50 else 42}', INK, 5)
    p.path('M43 64 Q50 72 57 64Z' if not angry else 'M38 69 L62 69 L58 63 L42 63Z', INK, '', False)
    return p.gloss(28, 43, 11, 3, -6)
def bolt(c=GOLD): return Pic().path('M58 6 L20 56 L44 56 L36 94 L80 40 L55 40 Z', c).gloss(47, 28, 3.5, 12, 36)
def clover():
    p = Pic().stroke('M50 54 Q54 78 66 90', '#2fa84c', 7)
    for a in range(4): p.path('M50 50 C30 40 28 16 40 14 C46 13 50 20 50 22 C50 20 54 13 60 14 C72 16 70 40 50 50Z', GREEN, f'rotate({45 + a * 90} 50 50)')
    for a in range(4): p.raw(f'<path d="M50 46 L50 28" stroke="#c9ffcf" stroke-width="3" stroke-linecap="round" transform="rotate({45 + a * 90} 50 50)"/>')
    return p

I = {}
def icon(f): I[f.__name__] = f(); return f
@icon
def Shop():
    p = Pic().stroke('M34 38 C32 10 68 10 66 38', '#ffffff', 6).path('M16 34 L84 34 L92 92 L8 92Z', PINK).path('M16 34 L84 34 L86 48 L14 48Z', '#ff9fd0', '', False)
    return p.path(star(50, 68, 18), GOLD).gloss(24, 60, 3.4, 15, 8)
@icon
def Pigeons(): return bird()
@icon
def Rebirth(): return arrow_ring(PURPLE).path(star(48, 54, 15), GOLD)
@icon
def Skins():
    p = Pic().path('M50 10 C78 10 94 30 92 50 C90 66 72 60 66 66 C60 74 72 90 50 90 C24 90 8 72 8 50 C8 26 26 10 50 10Z', CREAM)
    for x, y, c in ((30, 34, RED), (52, 25, GOLD), (73, 38, GREEN), (25, 57, BLUE), (41, 74, PURPLE)): p.circ(x, y, 7.6, c, False).gloss(x - 2, y - 3, 2.6, 1.6)
    return p
@icon
def Codes():
    p = Pic().path('M6 28 L94 28 L94 42 A9 9 0 0 0 94 60 L94 74 L6 74 L6 60 A9 9 0 0 0 6 42Z', GREEN).path(star(34, 51, 15), WHITE, '', False)
    for y in (33, 43, 53, 63): p.box(60, y, 4, 6, 1.5, WHITE, 0, False)
    return p.box(71, 40, 14, 6, 3, WHITE, 0, False).box(71, 54, 10, 6, 3, WHITE, 0, False)
def crown(c=GOLD): return Pic().path('M10 30 L30 50 L50 16 L70 50 L90 30 L82 80 L18 80Z', c).circ(10, 28, 6, RED).circ(50, 14, 6.5, CYAN).circ(90, 28, 6, RED).box(18, 70, 64, 12, 3, mix(c, '#ff7a1a', .4)).circ(50, 76, 5, PINK, False).gloss(30, 62, 10, 2.5)
@icon
def Host(): return crown()
@icon
def Home():
    p = Pic().box(66, 14, 12, 26, 2, '#c9a2ff').path('M18 46 L82 46 L82 90 L18 90Z', CREAM)
    p.path('M50 8 C56 8 92 42 94 48 C96 56 86 58 80 55 C76 60 68 60 65 55 C60 60 53 60 50 55 C47 60 40 60 35 55 C32 60 24 60 20 55 C14 58 4 56 6 48 C8 42 44 8 50 8Z', RED)
    p.path('M40 90 L40 72 C40 60 60 60 60 72 L60 90Z', '#b0683a').dot(55, 78, 2.2, GOLD).circ(28, 71, 6.5, CYAN, False).circ(72, 71, 6.5, CYAN, False)
    return p.gloss(36, 28, 13, 3.8, -42)
@icon
def Plaza():
    p = Pic().path('M50 94 L8 26 C30 8 70 8 92 26Z', GOLD).path('M4 28 C28 2 72 2 96 28 C98 36 90 38 86 34 C64 16 36 16 14 34 C10 38 2 36 4 28Z', CRUST)
    for x, y, r in ((36, 42, 8), (62, 38, 8.5), (51, 62, 7.5)): p.circ(x, y, r, RED, False).dot(x - 2, y - 2, 1.7, '#ffc0c0')
    return p.path('M47 46 Q54 42 55 50 Q49 53 47 46Z', GREEN, '', False)
@icon
def Shield(): return shield(BLUE).thin('M36 51 L47 62 L66 39', '#fff', 8)
@icon
def Sprint():
    p = Pic().path('M26 22 L50 22 C50 40 62 46 78 50 C92 54 94 64 92 72 L20 72 C18 54 28 44 26 22Z', GREEN).path('M18 70 L94 70 C94 84 88 86 80 86 L26 86 C18 86 17 78 18 70Z', WHITE)
    for k in range(3): p.thin(f'M{46 + k * 8} {40 + k * 5} L{38 + k * 8} {48 + k * 4}', '#fff', 4)
    return p.stroke('M4 38 L14 38', WHITE, 4).stroke('M2 54 L10 54', WHITE, 4)
@icon
def Crumbs(): return loaf()
@icon
def Token(): return coin(ORANGE).path('M50 78 L28 36 C40 27 60 27 72 36Z', GOLD, '', False).circ(44, 42, 4.6, RED, False).circ(57, 44, 4.6, RED, False).circ(50, 58, 4, RED, False)
def croissant():
    p = Pic().path('M8 66 C6 30 34 14 50 14 C66 14 94 30 92 66 C92 78 80 78 76 68 C70 52 60 48 50 48 C40 48 30 52 24 68 C20 78 8 78 8 66Z', ORANGE)
    for d in ('M34 20 Q32 38 37 50', 'M66 20 Q68 38 63 50', 'M17 38 Q24 48 27 60', 'M83 38 Q76 48 73 60'): p.thin(d, '#a2481e', 4)
    return p.gloss(50, 22, 10, 3.5).gloss(24, 34, 7, 3, -48)
@icon
def Rain(): return croissant().stroke('M30 84 L26 94', CYAN, 5).stroke('M50 70 L47 84', CYAN, 5).stroke('M70 84 L67 94', CYAN, 5)
@icon
def BossBaker():
    p = Pic().circ(50, 60, 33, SKIN).path('M22 40 C4 34 12 10 30 14 C36 2 64 2 70 14 C88 10 96 34 78 40 L76 46 L24 46Z', WHITE)
    for x, a, b in ((36, 46, 53), (64, 53, 46)): p.circ(x, 60, 7, WHITE).dot(x, 61, 3.8, RED).thin(f'M{x - 10} {a} L{x + 10} {b}', INK, 5.5)
    return p.oval(50, 69, 6, 5, '#ff8a7a', 0, False).path('M50 74 C38 68 28 76 20 72 C24 88 44 88 50 80 C56 88 76 88 80 72 C72 76 62 68 50 74Z', BROWN).gloss(38, 18, 8, 3.5, -14)
@icon
def BossJelly():
    p = Pic().path('M10 88 C8 48 22 26 50 26 C78 26 92 48 90 88 C82 96 76 86 70 90 C62 97 56 88 50 90 C42 97 36 88 30 90 C24 96 16 94 10 88Z', PINK).path('M30 30 L26 8 L40 18 L50 4 L60 18 L74 8 L70 30Z', GOLD)
    for x, a, b in ((36, 44, 51), (64, 51, 44)): p.circ(x, 58, 8, WHITE).dot(x, 59, 4.6, INK).thin(f'M{x - 10} {a} L{x + 10} {b}', INK, 5)
    return p.path('M40 72 Q50 66 60 72 Q56 82 50 82 Q44 82 40 72Z', INK, '', False).gloss(22, 54, 4, 12, 14)
@icon
def BossRobo(): return toaster(True)
@icon
def BossGull():
    p = Pic().circ(50, 60, 32, WHITE).path('M6 42 C20 8 80 8 94 42 C70 32 30 32 6 42Z', '#39386e').path('M30 44 L50 50 L44 64 L28 60Z', INK, '', False).circ(66, 54, 7.5, GOLD).dot(66, 55, 3.6, INK).thin('M56 43 L76 49', INK, 5)
    return p.path('M38 68 C50 60 68 62 84 74 C70 82 48 82 38 68Z', ORANGE).oval(50, 25, 9, 5, CRUST, 0, False).thin('M22 34 L80 34', GOLD, 4).gloss(34, 20, 9, 3, -14)
@icon
def Luck(): return clover()
@icon
def Dash(): return Pic().path('M6 30 C30 34 40 20 52 18 L48 34 L94 50 L48 66 L52 82 C40 80 30 66 6 70 C22 56 22 44 6 30Z', WHITE).gloss(62, 45, 14, 3, 18, .0)
@icon
def Boxes():
    p = Pic().path('M6 52 L50 38 L94 52 L94 72 L50 94 L6 72Z', '#e0a05a').path('M6 52 L50 70 L94 52 L50 38Z', '#ffd9a0').path('M8 48 L50 30 L92 46 L80 10 L38 4Z', '#f2b870')
    return p.circ(52, 25, 13, RED, False).thin('M48 21 Q49 16 54 17 Q60 20 53 26 L53 28', '#fff', 4).dot(53, 33, 2.3, '#fff').oval(50, 55, 25, 9, GOLD, 0, False).oval(40, 54, 5, 2.4, RED, 0, False).oval(58, 58, 5, 2.4, RED, 0, False).oval(57, 51, 4, 2, RED, 0, False)
@icon
def Toaster(): return toaster()
@icon
def Bath():
    p = Pic().path('M10 48 L90 48 C90 72 74 84 50 84 C26 84 10 72 10 48Z', PINK).box(36, 80, 28, 12, 4, '#ff9ccb').oval(50, 48, 40, 9, CYAN)
    return p.path('M50 6 C60 20 66 26 66 33 A16 16 0 0 1 34 33 C34 26 40 20 50 6Z', BLUE).gloss(44, 32, 3.4, 7, 14).gloss(24, 62, 4, 9, -18)
def gear2(c):
    p = Pic()
    for k in range(4): p.box(41, 4, 18, 92, 5, c, k * 45)
    return p.circ(50, 50, 33, c, False).circ(50, 50, 13, '#4b2f86', False).gloss(36, 30, 9, 4, -40)
@icon
def Upgrades(): return Pic().group(gear2(GREY), 'translate(-4 24) scale(.74)').path('M66 6 L94 38 L78 38 L78 70 L54 70 L54 38 L38 38Z', GREEN).gloss(60, 26, 8, 2.8, -49)
@icon
def Secret():
    p = Pic().path('M34 30 C6 44 4 94 50 94 C96 94 94 44 66 30Z', PURPLE).path('M30 12 L70 12 L64 32 L36 32Z', '#c59aff').box(30, 27, 40, 8, 4, GOLD)
    return p.thin('M41 56 Q42 45 51 45 Q62 47 58 57 Q52 62 51 68', '#fff', 7).dot(51, 80, 4.4, '#fff').gloss(24, 58, 4, 11, 22)
def magnet(): return Pic().path('M12 12 L36 12 L36 50 C36 68 64 68 64 50 L64 12 L88 12 L88 50 C88 100 12 100 12 50Z', RED).box(12, 12, 24, 17, 1, STEEL, 0, False).box(64, 12, 24, 17, 1, STEEL, 0, False).gloss(20, 52, 3.6, 15, -6)
@icon
def AutoCollect(): return magnet()
@icon
def TurboHatch(): return crate(ORANGE).group(bolt(WHITE), 'translate(24 34) scale(.56)')
def jet():
    p = Pic().path('M30 20 C30 4 50 4 50 20 L50 66 L30 66Z', BLUE).path('M50 20 C50 4 70 4 70 20 L70 66 L50 66Z', BLUE).box(26, 34, 48, 10, 4, GOLD)
    for x in (40, 60): p.path(f'M{x - 9} 68 L{x + 9} 68 C{x + 10} 82 {x} 94 {x} 96 C{x} 94 {x - 10} 82 {x - 9} 68Z', ORANGE).path(f'M{x - 4} 70 L{x + 4} 70 L{x} 84Z', '#fff2a0', '', False)
    return p.path('M30 40 L10 64 L30 62Z', RED).path('M70 40 L90 64 L70 62Z', RED).gloss(36, 22, 2.8, 9)
@icon
def VIPJetDash(): return jet()
@icon
def AutoShield(): return shield(GREEN).raw('<g transform="translate(26 28) scale(.48)"><path d="M76 34 A31 31 0 1 0 81 56" fill="none" stroke="#fff" stroke-width="15" stroke-linecap="round"/><path d="M58 38 L96 44 L90 6Z" fill="#fff"/></g>')
@icon
def GoldenBaguette(): return baguette(GOLD, '#fff6c8').path(star(22, 24, 13, .3, 4), WHITE).path(star(80, 78, 10, .3, 4), WHITE)
def num(p, t, x, y, k, c=WHITE):  # simple fat digits / signs
    G = {'2': 'M0 6 C2 -4 18 -4 18 7 C18 16 2 20 1 30 L19 30', 'x': 'M0 12 L14 30 M14 12 L0 30', '+': 'M8 4 L8 28 M-4 16 L20 16', '?': 'M0 7 C1 -5 19 -4 18 8 C17 16 9 16 9 22', '!': 'M0 0 L0 18'}
    return p.raw(f'<g transform="translate({x} {y}) scale({k})"><path d="{G[t]}" fill="none" stroke="{INK}" stroke-width="18" stroke-linecap="round" stroke-linejoin="round"/><path d="{G[t]}" fill="none" stroke="{c}" stroke-width="8.5" stroke-linecap="round" stroke-linejoin="round"/></g>')
@icon
def DoubleCrumbs():
    p = Pic().group(loaf(), 'translate(12 0) scale(.76)').group(loaf(), 'translate(0 24) scale(.8)')
    return num(num(p, 'x', 50, 58, .95), '2', 70, 58, .95, GOLD)
@icon
def CrumbsS(): return loaf()
@icon
def CrumbsM(): return Pic().group(loaf(), 'translate(22 2) scale(.68)').group(loaf(), 'translate(0 32) scale(.74)')
@icon
def CrumbsL(): return Pic().group(loaf(), 'translate(19 -10) scale(.62)').group(loaf(), 'translate(-2 20) scale(.62)').group(loaf(), 'translate(38 22) scale(.62)').group(loaf(), 'translate(16 46) scale(.68)')
@icon
def SafeToastTicket(): return Pic().path('M6 26 L94 26 L94 41 A9 9 0 0 0 94 59 L94 74 L6 74 L6 59 A9 9 0 0 0 6 41Z', GOLD).path('M36 64 L36 50 C28 44 32 34 40 36 C46 32 56 32 60 36 C68 34 72 44 64 50 L64 64Z', CRUST, '', False).thin('M43 52 L49 58 L58 46', '#fff', 5).gloss(24, 33, 12, 2.4)
@icon
def InstantWash():
    p = Pic().box(18, 40, 64, 46, 14, CYAN).box(18, 56, 64, 14, 0, WHITE, 0, False)
    for x, y, r in ((28, 28, 12), (52, 20, 15), (74, 32, 10), (84, 14, 6)): p.circ(x, y, r, '#d4f4ff').gloss(x - r * .3, y - r * .35, r * .3, r * .2, -30, .95)
    return p
@icon
def MutationReroll():
    p = Pic().box(16, 16, 68, 68, 16, PURPLE, -10)
    for x, y, c in ((34, 38, GOLD), (62, 32, CYAN), (50, 50, WHITE), (38, 67, PINK), (67, 62, GREEN)): p.circ(x, y, 6.6, c, False)
    return p.gloss(34, 25, 13, 2.8, -10)
def Token_(): return coin(ORANGE).path('M50 78 L28 36 C40 27 60 27 72 36Z', GOLD, '', False).circ(44, 42, 4.6, RED, False).circ(57, 46, 4.6, RED, False)
I['BossTokenPack5'] = Pic().group(Token_(), 'translate(30 2) scale(.56)').group(Token_(), 'translate(0 18) scale(.56)').group(Token_(), 'translate(28 38) scale(.62)')
@icon
def ServerCroissantRain(): return Pic().group(croissant(), 'translate(20 -4) scale(.6)').group(croissant(), 'translate(-2 34) scale(.56)').group(croissant(), 'translate(42 38) scale(.6)')
@icon
def ServerLuck15(): return num(num(Pic().group(clover(), 'translate(-2 -4) scale(.86)'), 'x', 52, 60, .9), '2', 71, 60, .9, GOLD)
@icon
def SpawnBossNow():
    p = Pic().path('M50 6 C78 6 92 26 90 48 C89 58 82 62 80 66 L78 80 C64 84 36 84 22 80 L20 66 C18 62 11 58 10 48 C8 26 22 6 50 6Z', WHITE)
    p.oval(32, 47, 11, 13, RED, 14).oval(68, 47, 11, 13, RED, -14).path('M50 58 L44 70 L56 70Z', INK, '', False)
    for x in (36, 50, 64): p.thin(f'M{x} 75 L{x} 82', INK, 3.5)
    return p.gloss(34, 18, 12, 4, -20)
def plot(): return Pic().path('M50 20 L94 44 L50 70 L6 44Z', GREEN).path('M6 44 L50 70 L50 88 L6 60Z', BROWN).path('M94 44 L50 70 L50 88 L94 60Z', '#c47a45')
@icon
def ExtraPlotExpansion(): return num(plot(), '+', 42, 12, 1.5, GOLD)
@icon
def PlotSlots(): return plot().group(bird(), 'translate(30 2) scale(.4)')
@icon
def LootCap(): return Pic().path('M10 50 L90 50 L82 92 L18 92Z', '#c47a45').box(6, 44, 88, 13, 5, '#e6a05c').group(loaf(), 'translate(8 0) scale(.46)').group(loaf(), 'translate(44 -2) scale(.48)').group(loaf(), 'translate(27 12) scale(.46)').box(6, 44, 88, 13, 5, '#e6a05c').thin('M34 64 L36 84 M50 64 L50 84 M66 64 L64 84', '#8a4a28', 4)
@icon
def ShieldTech(): return shield(PURPLE).raw(f'<path d="{star(50, 50, 17)}" fill="{GOLD}" stroke="{INK}" stroke-width="3" stroke-linejoin="round"/>')
@icon
def ToasterLuck(): return Pic().group(toaster(), 'translate(0 4) scale(.82)').group(clover(), 'translate(48 44) scale(.5)')
@icon
def BaguettePower(): return baguette()
@icon
def CroissantMagnet(): return Pic().group(croissant(), 'translate(22 -8) scale(.54)').group(magnet(), 'translate(12 24) scale(.74)')
@icon
def SneakyHands(): return Pic().path('M30 92 L28 66 C16 56 10 46 18 42 C24 40 28 46 34 52 L34 22 C34 14 45 14 45 22 L46 16 C46 7 58 7 58 16 L58 22 C58 14 70 14 70 22 L70 32 C71 26 82 26 82 34 C82 56 80 60 72 70 L72 92Z', '#5b4a9c').box(26, 78, 50, 14, 4, RED).thin('M46 24 L46 44 M58 24 L58 44 M70 34 L70 48', '#392a70', 3.4)
def egg(c, spots):
    p = Pic().path('M50 6 C72 6 88 42 86 62 C84 82 68 94 50 94 C32 94 16 82 14 62 C12 42 28 6 50 6Z', c)
    for x, y, r, k in spots: p.circ(x, y, r, k, False)
    return p.gloss(33, 34, 5, 13, 22)
@icon
def Egg(): return egg('#fff0c8', ((38, 62, 10, PINK), (66, 48, 9, CYAN), (62, 76, 8, GREEN), (48, 26, 6, PURPLE)))
@icon
def EggGolden(): return egg(GOLD, ()).path(star(52, 56, 19), WHITE, '', False)
@icon
def EggGalaxy(): return egg('#5a35c8', ((40, 70, 11, '#ff6ad0'), (66, 60, 7, CYAN))).raw(''.join(f'<path d="{star(x, y, r, .3, 4)}" fill="#fff"/>' for x, y, r in ((58, 32, 9), (36, 48, 6), (70, 78, 6))))
@icon
def Admin(): return Pic().group(gear2(BLUE), 'translate(-4 -4) scale(.74)').group(Pic().path('M18 40 L82 40 L82 92 L18 92Z', GOLD).raw('') , 'translate(38 34) scale(.6)').stroke('M58 56 C58 38 80 38 80 56', STEEL, 5).path('M49 58 L88 58 L88 90 L49 90Z', GOLD).dot(68.5, 70, 5, INK).thin('M68.5 72 L68.5 81', INK, 4.5)
@icon
def Heart(): return Pic().path('M50 90 C20 68 6 50 8 32 C10 12 36 8 50 28 C64 8 90 12 92 32 C94 50 80 68 50 90Z', RED).gloss(28, 30, 9, 6, -38)
@icon
def Energy(): return bolt()
@icon
def Tired(): return Pic().group(bird(BLUE, None, None, 'tired'), 'translate(-4 16) scale(.84)').stroke('M66 8 L86 8 L68 30 L88 30', WHITE, 6).stroke('M52 18 L62 18 L53 29 L63 29', WHITE, 4)
@icon
def Fly(): return Pic().path('M50 62 C40 30 22 14 4 16 C6 24 10 28 14 30 C10 32 10 38 18 44 C14 46 18 54 26 56 C24 62 34 68 50 72Z', WHITE).path('M50 62 C60 30 78 14 96 16 C94 24 90 28 86 30 C90 32 90 38 82 44 C86 46 82 54 74 56 C76 62 66 68 50 72Z', WHITE).circ(50, 64, 12, GOLD)
@icon
def Gift(): return crate(PINK)
@icon
def Players(): return Pic().circ(30, 34, 15, SKIN).path('M6 84 C6 50 54 50 54 84Z', GREEN).circ(68, 38, 16, SKIN).path('M42 92 C42 54 96 54 96 92Z', BLUE)
@icon
def Ban(): return Pic().add('path fill-rule="evenodd" d="M50 8 A42 42 0 1 1 49.9 8Z M50 24 A26 26 0 1 0 50.1 24Z"', RED).box(14, 43, 72, 14, 4, RED, 45)
@icon
def Star(): return Pic().path(star(50, 54, 44), GOLD).gloss(38, 40, 5, 9, 28)
@icon
def Trophy(): return Pic().stroke('M24 22 C2 20 8 52 32 52', GOLD, 6).stroke('M76 22 C98 20 92 52 68 52', GOLD, 6).path('M22 10 L78 10 C78 44 70 58 56 62 L56 76 L70 80 L70 92 L30 92 L30 80 L44 76 L44 62 C30 58 22 44 22 10Z', GOLD).path(star(50, 34, 13), WHITE, '', False).gloss(31, 28, 3, 11, -6)
@icon
def Close(): return Pic().stroke('M24 24 L76 76 M76 24 L24 76', WHITE, 16)
@icon
def Lock(): return Pic().stroke('M32 46 C32 10 68 10 68 46', STEEL, 10).box(18, 44, 64, 48, 10, GOLD).dot(50, 64, 7, INK).thin('M50 66 L50 78', INK, 6)

# ------------------------------------------------------------------ atlases: 4 x 4 cells of 256 px
def png(svg, size): return Image.open(BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=svg, width=size, height=size)))).convert('RGBA')
def bleed(im):  # colour under transparent pixels = ink, so scaled edges never turn white
    a = np.array(im); a[a[..., 3] == 0, :3] = hx(INK); return Image.fromarray(a)
def icons():
    names, rects = sorted(I), {}
    for s in range(0, len(names), 16):
        sheet = Image.new('RGBA', (1024, 1024))
        for k, n in enumerate(names[s:s + 16]):
            x, y = k % 4 * 256, k // 4 * 256
            sheet.paste(png(I[n].svg(), 244), (x + 6, y + 6)); rects[n] = [s // 16 + 1, x, y]
        bleed(sheet).save(f'{OUT}/icons{s // 16 + 1}.png')
    json.dump(rects, open(f'{OUT}/icons.json', 'w'), indent=0)
    return (len(names) + 15) // 16

# ------------------------------------------------------------------ seamless textures (512 px): light greys that tint with the part colour
rng = np.random.default_rng(7)
def tile(svg, size=512): return png(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">{svg}</svg>', size)
def wrap(draw):  # repeats a drawing on all 9 neighbours, so it continues over the edge
    return ''.join(f'<g transform="translate({x} {y})">{draw}</g>' for x in (-512, 0, 512) for y in (-512, 0, 512))
def blobs(n, r0, r1, colors, kind='circle', op=.5):
    o = ''
    for _ in range(n):
        x, y, r, c = rng.uniform(0, 512), rng.uniform(0, 512), rng.uniform(r0, r1), colors[rng.integers(len(colors))]
        if kind == 'circle': o += f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{r:.0f}" ry="{r * rng.uniform(.6, 1):.0f}" fill="{c}" opacity="{op}"/>'
        elif kind == 'blade':
            b = rng.uniform(-9, 9); o += f'<path d="M{x - 5:.0f} {y:.0f} Q{x:.0f} {y - r * .6:.0f} {x + b:.0f} {y - r:.0f} Q{x + 4:.0f} {y - r * .5:.0f} {x + 5:.0f} {y:.0f}Z" fill="{c}" opacity="{op}"/>'
        else: o += f'<rect x="{x:.0f}" y="{y:.0f}" width="{r * 2.4:.0f}" height="{r:.0f}" rx="{r / 2:.0f}" transform="rotate({rng.uniform(0, 180):.0f} {x:.0f} {y:.0f})" fill="{c}" opacity="{op}"/>'
    return o
T = {}
def bricks(rows, cols, gap, r, c0='#f4f4f4', c1='#dcdce4', mortar='#b4b0c4'):
    h, w, o = 512 / rows, 512 / cols, f'<rect width="512" height="512" fill="{mortar}"/>'
    for j in range(rows):
        for i in range(-1, cols + 1):
            x, y, c = (i + (j % 2) * .5) * w + gap / 2, j * h + gap / 2, mix(c0, c1, ((i % cols) * 7 + j * 5) % 5 / 4)
            o += f'<rect x="{x}" y="{y + 5}" width="{w - gap}" height="{h - gap}" rx="{r}" fill="#8a86a4"/><rect x="{x}" y="{y}" width="{w - gap}" height="{h - gap - 3}" rx="{r}" fill="{c}"/><rect x="{x + 10}" y="{y + 6}" width="{w - gap - 34}" height="5" rx="2.5" fill="#fff" opacity=".9"/>'
    return o
def make_tiles():
    T['brick'] = tile(bricks(6, 3, 12, 14))
    T['tiles'] = tile(bricks(4, 4, 10, 22))
    g = '<rect width="512" height="512" fill="#f1f1f1"/>' + wrap(blobs(16, 40, 90, ['#ffffff', '#dfe4da'], op=.45) + blobs(150, 16, 34, ['#ffffff', '#cdd6c6', '#dde3d4'], 'blade', .8))
    T['grass'] = tile(g)
    cob = '<rect width="512" height="512" fill="#a9a5c0"/>'; o = ''
    for j in range(6):
        for i in range(5):
            x, y = (i + .5 + (j % 2) * .5) * 102.4 + rng.uniform(-6, 6), (j + .5) * 85.3 + rng.uniform(-4, 4); rx, ry = rng.uniform(42, 47), rng.uniform(34, 38); c = mix('#ffffff', '#d6d3e4', rng.uniform(0, 1))
            o += f'<rect x="{x - rx:.0f}" y="{y - ry + 5:.0f}" width="{2 * rx:.0f}" height="{2 * ry:.0f}" rx="26" fill="#85809f"/><rect x="{x - rx:.0f}" y="{y - ry:.0f}" width="{2 * rx:.0f}" height="{2 * ry - 3:.0f}" rx="26" fill="{c}"/><ellipse cx="{x - rx * .25:.0f}" cy="{y - ry * .55:.0f}" rx="{rx * .45:.0f}" ry="5" fill="#fff" opacity=".9"/>'
    T['cobble'] = tile(cob + wrap(o))
    w = '<rect width="512" height="512" fill="#8d8598"/>'
    for j in range(4):
        w += f'<rect y="{j * 128 + 4}" width="512" height="120" rx="10" fill="{["#f6f3f0", "#e6e1de", "#f1eeea", "#dfdad8"][j]}"/><rect y="{j * 128 + 8}" width="512" height="6" fill="#fff" opacity=".8"/>'
        for k in range(3): y = j * 128 + 36 + k * 28; w += f'<path d="M0 {y} C128 {y - 14} 200 {y + 14} 256 {y} S420 {y - 12} 512 {y}" fill="none" stroke="#b9b1b4" stroke-width="5" opacity=".75"/>'
        x = [380, 120, 290, 60][j]; w += f'<rect x="{x}" y="{j * 128 + 4}" width="7" height="120" fill="#8d8598"/><circle cx="{x - 18}" cy="{j * 128 + 24}" r="6" fill="#8d8598"/><circle cx="{x + 26}" cy="{j * 128 + 24}" r="6" fill="#8d8598"/><ellipse cx="{(x + 250) % 512}" cy="{j * 128 + 66}" rx="26" ry="13" fill="none" stroke="#b9b1b4" stroke-width="5"/>'
    T['wood'] = tile(w)
    s = '<rect width="512" height="512" fill="#eeeef2"/>' + wrap(blobs(70, 5, 9, ['#ff6ab0', '#ffd23a', '#48c8ff', '#62dc70', '#a86bff', '#ffffff'], 'bar', 1))
    T['sprinkle'] = tile(s)
    T['stripes'] = tile('<rect width="512" height="512" fill="#ffffff"/>' + ''.join(f'<path d="M{x} 0 L{x + 128} 0 L{x - 384} 512 L{x - 512} 512Z" fill="#dcdae8"/>' for x in range(0, 1100, 256)))
    ck = '<rect width="512" height="512" fill="#ffffff"/>'
    for j in range(4):
        for i in range(4):
            if (i + j) % 2: ck += f'<rect x="{i * 128}" y="{j * 128}" width="128" height="128" fill="#d9d4ea"/>'
            ck += f'<rect x="{i * 128 + 7}" y="{j * 128 + 7}" width="114" height="114" rx="18" fill="none" stroke="#fff" stroke-width="5" opacity=".65"/>'
    T['check'] = tile(ck)
    sc = '<rect width="512" height="512" fill="#e2deec"/>'
    for j in range(9, -2, -1):
        for i in range(-1, 5):
            x, y = (i + .5 + (j % 2) * .5) * 128, j * 64; sc += f'<path d="M{x - 62} {y - 70} L{x + 62} {y - 70} L{x + 62} {y + 10} A62 50 0 0 1 {x - 62} {y + 10}Z" fill="{["#ffffff", "#ece8f4", "#f7f4fb", "#e6e1f0"][(i * 2 + j) % 4]}" stroke="#a7a0bd" stroke-width="6"/><path d="M{x - 40} {y + 28} Q{x} {y + 50} {x + 34} {y + 30}" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" opacity=".9"/>'
    T['roof'] = tile(sc)
    sw = '<rect width="512" height="512" fill="#f3f2f7"/>' + wrap(''.join(f'<path d="M{x} {y} a26 26 0 1 1 -26 26 a18 18 0 1 1 18 18" fill="none" stroke="#d5d1e2" stroke-width="10" stroke-linecap="round"/>' for x, y in ((90, 60), (330, 40), (210, 210), (440, 250), (70, 330), (320, 390))))
    T['swirl'] = tile(sw)
    # interface: soft patterns with transparency, laid over any coloured panel
    def ui(shape, n=4):
        step = 512 / n; return png('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">' + wrap(''.join(f'<g transform="translate({(i + (j % 2) * .5) * step + step / 2:.0f} {j * step + step / 2:.0f}) rotate({-18 + 36 * ((i + j) % 2)})">{shape}</g>' for i in range(n) for j in range(n))) + '</svg>', 512)
    W = 'fill="#fff" opacity="0.16"'
    T['ui_bread'] = ui(f'<path d="M-38 6 C-42 -18 -20 -26 0 -26 C20 -26 42 -18 38 6 C36 24 20 24 0 24 C-20 24 -36 24 -38 6Z" {W}/><path d="M-16 -16 L-8 8 M4 -18 L12 6" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity=".2"/>')
    T['ui_feather'] = ui(f'<path d="M0 -42 C26 -24 24 14 0 34 C-24 14 -26 -24 0 -42Z" {W}/><path d="M0 -24 L0 48" stroke="#fff" stroke-width="5" stroke-linecap="round" opacity=".2"/>')
    T['ui_star'] = ui(f'<path d="{star(0, 0, 36)}" stroke="#fff" stroke-width="8" stroke-linejoin="round" {W}/>')
    stripes = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">' + ''.join(f'<path d="M{x} 0 L{x + 64} 0 L{x - 448} 512 L{x - 512} 512Z" fill="#fff" opacity=".13"/>' for x in range(0, 1100, 128)) + '</svg>'
    T['ui_stripes'] = png(stripes, 512)
    rays = ''.join(f'<path d="M256 256 L{256 + 400 * math.cos(math.radians(a - 7))} {256 + 400 * math.sin(math.radians(a - 7))} L{256 + 400 * math.cos(math.radians(a + 7))} {256 + 400 * math.sin(math.radians(a + 7))}Z" fill="url(#r)"/>' for a in range(0, 360, 30))
    T['rays'] = png(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs><radialGradient id="r" gradientUnits="userSpaceOnUse" cx="256" cy="256" r="256"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>{rays}</svg>', 512)
    T['glow'] = png('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs><radialGradient id="r"><stop offset="0" stop-color="#fff"/><stop offset=".35" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><rect width="512" height="512" fill="url(#r)"/></svg>', 256)
    # glossy button and window frames for 9-slice: white, tinted in game. 128 px, corner 40
    T['btn'] = png(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><defs><linearGradient id="a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#d9d6e8"/></linearGradient></defs><rect x="3" y="3" width="122" height="122" rx="36" fill="#5f5888"/><rect x="3" y="3" width="122" height="110" rx="36" fill="url(#a)"/><rect x="11" y="10" width="106" height="44" rx="26" fill="#fff" opacity=".85"/></svg>', 256)
    for k, im in T.items():
        if k.startswith(('ui_', 'rays', 'glow')): a = np.array(im); a[..., :3] = 255; im = Image.fromarray(a)
        im.save(f'{OUT}/{k}.png')
if __name__ == '__main__':
    n = icons(); make_tiles(); print(n, 'atlases', len(I), 'icons', len(T), 'textures')
