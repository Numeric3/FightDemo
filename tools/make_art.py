#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""make_art.py - dessine le jeu de combat, sans aucun fichier emprunte.

Pourquoi un script et pas des images trouvees : chaque pixel est calcule, donc
l'art est reproductible a l'octet pres, il n'a pas de licence inconnue, et les
verrous d'image du jeu comparent des formes dont on connait la position exacte.

Relancer :  python tools/make_art.py

Sorties (assets/) :
  fighter_ruby.png  384x64  8 poses de 48x64, RGBA, fond transparent
  fighter_jade.png  384x64  la meme silhouette, autre palette
  arena.png         960x540 decor de fond, opaque
  spark.png         32x32   etincelle d'impact
  ring.png          48x48   onde de choc (K.O.)
  shadow.png        40x12   ombre au sol, alpha progressif
  whoosh.wav hit.wav hit_heavy.wav block.wav ko.wav bell.wav cheer.wav melody.wav

Les 8 poses, dans cet ordre (index = frame de la feuille) :
  0 garde haute  1 garde basse  2 pas avant  3 pas arriere
  4 direct       5 coupe         6 bloque     7 encaisse
"""
import array
import math
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
NOVA_TOOLS = os.path.normpath(os.path.join(HERE, "..", "..", "Nova", "tools"))
sys.path.insert(0, NOVA_TOOLS)
import nova_make_art as art          # Img, save_png, Lcg, shade, SR

Img, save_png, Lcg, shade = art.Img, art.save_png, art.Lcg, art.shade
T0 = (0, 0, 0, 0)
OUT = os.path.normpath(os.path.join(HERE, "..", "assets"))

U = 4                               # un cran de la grille fait 4 pixels
FW, FH = 12, 16                     # largeur et hauteur logiques d'une pose
POSES = ["guard", "guard2", "step1", "step2", "punch", "kick", "block", "hurt"]


def px(x, y):
    """Coordonnee logique -> coordonnee de pixels."""
    return x * U, y * U


def seg(img, a, b, c, w=2, outline=None):
    """Tracer epais entre deux points logiques, avec un lisere sombre autour."""
    if outline is not None:
        _line(img, a, b, outline, w + 2)
    _line(img, a, b, c, w)


def _line(img, a, b, c, w):
    x0, y0 = px(*a)
    x1, y1 = px(*b)
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    half = w // 2
    for i in range(n + 1):
        t = i / float(n)
        cx = int(round(x0 + (x1 - x0) * t))
        cy = int(round(y0 + (y1 - y0) * t))
        for dy in range(-half, half + 1):
            for dx in range(-half, half + 1):
                img.set(cx + dx, cy + dy, c)


def boxl(img, a, b, c, outline=None):
    """Rectangle en coordonnees logiques (a = haut gauche, b = bas droite)."""
    x, y = px(*a)
    x2, y2 = px(*b)
    if outline is not None:
        img.rect(x - 1, y - 1, (x2 - x) + 3, (y2 - y) + 3, outline)
    img.rect(x, y, x2 - x + 1, y2 - y + 1, c)


def fist(img, p, c, ol):
    """Poing : un carre de 3 cranes autour du point logique p."""
    boxl(img, (p[0] - 1, p[1] - 1), (p[0] + 1, p[1] + 1), c, ol)


def fighter(pal, pose):
    """Une pose 48x64, personnage vu de profil, tourne vers la droite."""
    img = Img(FW * U, FH * U, T0)
    ol = pal["outline"]
    skin, gi, trim, belt, hair = (pal["skin"], pal["gi"], pal["trim"],
                                  pal["belt"], pal["hair"])
    gi_d = shade(gi, 0.72)
    skin_d = shade(skin, 0.85)
    # squelette : epaule, hanche + membres (coude puis main, genou puis pied)
    ep, hanche = (6, 5), (6, 9)
    bras_ar = [(4, 7), (3, 6)]
    bras_av = [(8, 7), (9, 6)]
    jambes = [((5, 12), (4, 15)), ((7, 12), (8, 15))]
    if pose == "guard2":
        bras_ar, bras_av = [(4, 8), (4, 7)], [(8, 8), (9, 7)]
    elif pose == "step1":
        jambes = [((5, 12), (3, 15)), ((7, 12), (9, 14))]
    elif pose == "step2":
        jambes = [((5, 12), (6, 15)), ((7, 12), (10, 15))]
    elif pose == "punch":
        bras_av, bras_ar = [(9, 6), (10, 5)], [(4, 7), (3, 6)]
        ep = (5, 5)
    elif pose == "kick":
        jambes = [((5, 12), (4, 15)), ((8, 10), (10, 10))]
        bras_av, bras_ar = [(7, 8), (6, 9)], [(3, 7), (2, 6)]
        ep = (5, 5)
    elif pose == "block":
        bras_av, bras_ar = [(8, 6), (8, 4)], [(7, 7), (7, 5)]
    elif pose == "hurt":
        ep = (5, 5)
        bras_av, bras_ar = [(8, 4), (9, 3)], [(3, 4), (2, 3)]
        jambes = [((5, 12), (3, 15)), ((7, 12), (9, 15))]

    # l'ordre de dessin donne la profondeur : jambes, bras arriere, torse, tete, bras avant
    for gen, pied in jambes:
        seg(img, hanche, gen, gi_d, 3, ol)
        seg(img, gen, pied, skin_d, 3, ol)
        boxl(img, (pied[0] - 1, pied[1]), (pied[0] + 1, pied[1] + 1), ol)
    seg(img, ep, bras_ar[0], gi_d, 3, ol)
    seg(img, bras_ar[0], bras_ar[1], gi_d, 2, ol)
    fist(img, bras_ar[1], skin_d, ol)

    boxl(img, (4, 5), (8, 10), gi, ol)
    boxl(img, (6, 5), (8, 8), trim)                  # revers du gi
    boxl(img, (4, 10), (8, 10), belt, ol)
    boxl(img, (5, 1), (8, 4), skin, ol)
    boxl(img, (4, 0), (8, 2), hair, ol)
    if pal.get("tuft"):
        boxl(img, (3, 2), (4, 5), hair, ol)          # meche qui tombe dans le dos
    img.set(*px(8, 2), (28, 28, 40, 255))            # oeil

    seg(img, ep, bras_av[0], gi, 3, ol)
    seg(img, bras_av[0], bras_av[1], skin_d, 2, ol)
    fist(img, bras_av[1], skin_d, ol)
    return img


P1 = dict(outline=(24, 20, 30, 255), skin=(240, 198, 158, 255),
          gi=(238, 236, 232, 255), trim=(206, 52, 66, 255),
          belt=(28, 26, 34, 255), hair=(214, 62, 40, 255), tuft=True)
P2 = dict(outline=(20, 26, 24, 255), skin=(176, 128, 96, 255),
          gi=(38, 176, 156, 255), trim=(232, 214, 120, 255),
          belt=(22, 20, 26, 255), hair=(26, 24, 30, 255))


def sheet(pal):
    out = Img(FW * U * len(POSES), FH * U, T0)
    for i, p in enumerate(POSES):
        out.frame(i * FW * U, 0, fighter(pal, p))
    return out


def arena():
    """960x540 : nuit, lune, pagodes, lanternes, public, tatami."""
    w, h = 960, 540
    img = Img(w, h, (10, 14, 34, 255))
    rng = Lcg(20261105)
    for y in range(0, 300):                       # ciel en bandes
        k = 0.45 + 0.55 * (y / 300.0)
        img.rect(0, y, w, 1, shade((36, 46, 96, 255), k))
    for i in range(260):                          # etoiles
        img.set(int(rng.next() * w), int(rng.next() * 200), (226, 232, 255, 255))
    _disc(img, 760, 96, 44, (246, 240, 208, 255))     # lune
    _disc(img, 774, 88, 40, shade((36, 46, 96, 255), 0.45 + 0.55 * (88 / 300.0)))
    for x in range(w):                            # collines
        yb = int(286 - 34 * math.sin(x / 150.0) - 18 * math.sin(x / 41.0))
        img.rect(x, yb, 1, 300 - yb + 1, (22, 26, 52, 255))
    _pagode(img, 120, 196, (16, 18, 38, 255))
    _pagode(img, 640, 214, (14, 16, 34, 255))
    for x in range(24, w, 96):                    # lanternes
        _glow(img, x, 138, 34, (252, 168, 80, 26))
        _disc(img, x, 138, 11, (252, 176, 72, 255))
        img.rect(x - 1, 148, 3, 10, (70, 40, 24, 255))
    img.rect(0, 300, w, 26, (44, 34, 30, 255))    # mur du fond
    img.rect(0, 326, w, 4, (20, 16, 18, 255))
    for i in range(w // 8):                       # rangee de spectateurs
        x = i * 8 + (2 if rng.next() < 0.5 else 0)
        c = shade((96, 84, 128, 255), 0.6 + (i % 5) * 0.11)
        img.rect(x, 306 - (1 if i % 3 else 0), 7, 20, c)
    sol = 330
    img.rect(0, sol, w, h - sol, (78, 84, 58, 255))
    for k in range(12):                           # tatami en perspective
        y = sol + int(1.9 ** (k * 0.42) * 4)
        if y >= h:
            break
        img.rect(0, y, w, 1, (18, 20, 26, 255))
    for x in range(0, w, 64):                     # coutures verticales
        img.rect(x, sol, 2, h - sol, (60, 66, 44, 255))
    img.rect(0, sol, w, 6, (104, 110, 78, 255))   # lisere de fond de scene
    for i in range(3000):                         # grain du tapis
        img.set(int(rng.next() * w), sol + int(rng.next() * (h - sol)),
                shade((78, 84, 58, 255), 0.92 if (i & 1) else 1.08))
    img.rect(0, h - 26, w, 26, (40, 44, 32, 255))  # avant-plan
    return img


def _disc(img, cx, cy, r, c):
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                img.set(x, y, c)


def _glow(img, cx, cy, r, c):
    """Halos : mele la teinte de la lampe a ce qui est deja peint."""
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            d = math.hypot(x - cx, y - cy)
            if d <= r and 0 <= x < img.w and 0 <= y < img.h:
                k = (c[3] / 255.0) * (1.0 - d / r)
                o = img.get(x, y)
                img.set(x, y, (int(o[0] + (c[0] - o[0]) * k),
                               int(o[1] + (c[1] - o[1]) * k),
                               int(o[2] + (c[2] - o[2]) * k), 255))


def _pagode(img, x, ybase, c):
    for et in range(4):
        w = 92 - et * 18
        y = ybase - et * 26
        img.rect(x + (92 - w) // 2, y - 18, w, 18, c)
        img.rect(x + (92 - w) // 2 - 8, y - 24, w + 16, 6, c)
    img.rect(x + 40, ybase - 118, 12, 14, c)


def spark():
    """32x32 : huit branches inegales et un coeur brulant, fond transparent."""
    img = Img(32, 32, T0)
    for a in range(0, 360, 45):
        r = 15 if a % 90 == 0 else 9
        _pline(img, 16, 16, int(16 + r * math.cos(math.radians(a))),
               int(16 + r * math.sin(math.radians(a))), (255, 226, 120, 255), 3)
    _disc(img, 16, 16, 8, (255, 214, 96, 120))
    _disc(img, 16, 16, 5, (255, 248, 232, 255))
    return img


def ring():
    img = Img(48, 48, T0)
    for r in (22, 20, 17):
        c = (255, 255, 255, 255) if r == 22 else (190, 226, 255, 150)
        for a in range(0, 360, 3):
            img.set(int(24 + r * math.cos(math.radians(a))),
                    int(24 + r * math.sin(math.radians(a))), c)
    return img


def shadow():
    img = Img(40, 12, T0)
    for y in range(12):
        for x in range(40):
            d = math.hypot((x - 20) / 20.0, (y - 6) / 6.0)
            if d <= 1.0:
                img.set(x, y, (6, 8, 12, int(150 * (1.0 - d * 0.75))))
    return img


def _pline(img, x0, y0, x1, y1, c, w):
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    half = w // 2
    for i in range(n + 1):
        t = i / float(n)
        cx = int(round(x0 + (x1 - x0) * t))
        cy = int(round(y0 + (y1 - y0) * t))
        for dy in range(-half, half + 1):
            for dx in range(-half, half + 1):
                img.set(cx + dx, cy + dy, c)


# -----------------------------------------------------------------------------
# Sons : PCM 44,1 kHz 16 bits mono, generes par formule
# -----------------------------------------------------------------------------
SR = art.SR


def ecrire(path, echantillons):
    data = array.array("h", [int(max(-1.0, min(1.0, v)) * 32767) for v in echantillons])
    hdr = b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVE"
    hdr += b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16)
    hdr += b"data" + struct.pack("<I", len(data))
    with open(path, "wb") as f:
        f.write(hdr + data.tobytes())
    return len(hdr) + len(data.tobytes())


def noise(duree, volume=0.5, lp=0.25, decay=6.0, seed=7):
    """Rafale de bruit filtre (un impact, pas un bip) : passe-bas a un pole."""
    rng = Lcg(seed)
    n, etat, out = int(SR * duree), 0.0, []
    for i in range(n):
        u = i / float(n)
        etat += lp * (rng.next() * 2.0 - 1.0 - etat)
        out.append(etat * math.exp(-decay * u) * volume)
    return out


def tone(duree, freqs, volume=0.35, form="sin", decay=5.0):
    """Note dont la frequence suit la liste freqs au fil de la duree."""
    n, out, phase = int(SR * duree), [], 0.0
    for i in range(n):
        u = i / float(n)
        f = freqs[min(len(freqs) - 1, int(u * len(freqs)))]
        phase += 2 * math.pi * f / SR
        v = math.sin(phase) if form == "sin" else (1.0 if int(phase / math.pi) % 2 else -1.0)
        out.append(v * min(1.0, i / 150.0) * math.exp(-decay * u) * volume)
    return out


def main():
    if not os.path.isdir(OUT):
        os.makedirs(OUT)

    def bilan(nom, taille):
        print("%-16s %8d octets" % (nom, taille))

    bilan("fighter_ruby.png", _png("fighter_ruby.png", sheet(P1)))
    bilan("fighter_jade.png", _png("fighter_jade.png", sheet(P2)))
    bilan("arena.png", _png("arena.png", arena()))
    bilan("spark.png", _png("spark.png", spark()))
    bilan("ring.png", _png("ring.png", ring()))
    bilan("shadow.png", _png("shadow.png", shadow()))

    sons = {
        "whoosh.wav": tone(0.13, [820, 640, 430, 250], 0.22, decay=9.0),
        "hit.wav": noise(0.16, 0.85, lp=0.45, decay=16.0, seed=11),
        "hit_heavy.wav": noise(0.30, 1.0, lp=0.16, decay=7.0, seed=23),
        "block.wav": tone(0.09, [1700, 1300, 900], 0.30, form="sq", decay=13.0),
        "ko.wav": tone(0.55, [420, 300, 210, 150, 90], 0.45, decay=2.6),
        "bell.wav": tone(0.55, [1180, 1182, 1178, 1180], 0.40, decay=2.2),
        "cheer.wav": noise(1.10, 0.30, lp=0.10, decay=0.9, seed=41),
    }
    for nom, e in sons.items():
        bilan(nom, ecrire(os.path.join(OUT, nom), e))

    melodie = []
    pas = [(392, 0.16), (523, 0.16), (587, 0.16), (659, 0.32),
           (587, 0.16), (523, 0.16), (392, 0.32), (330, 0.32)]
    for f, d in pas:
        melodie += tone(d, [f, f], 0.20, form="sq", decay=1.6)
    bilan("melody.wav", ecrire(os.path.join(OUT, "melody.wav"), melodie))


def _png(nom, img):
    p = os.path.join(OUT, nom)
    save_png(p, img)
    return os.path.getsize(p)


if __name__ == "__main__":
    main()
