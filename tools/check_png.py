#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""check_png.py - verrou d'image de la demo de combat.

Pourquoi ce script existe : fight.au3 se termine par 0 meme si le draw est faux.
Un slot de vtable decale, une feuille mal chargee, un HUD a l'envers : le HRESULT
est S_OK (les methodes de dessin renvoient void) et le script "reussit". Le seul
temoin qui compte est ce que la carte graphique a vraiment peint au 420e pas.

Les coordonnees et les couleurs ci-dessous ne sont pas devinees : elles sont
mesurees sur la capture verrouillee (_arena.png sortie par fight.au3 /check,
bilan pas=420 vie1=52 vie2=93 frappe1=2 frappe2=6 etat=2). La tolerance laisse
vibrer l'antialiasing du texte, jamais l'interieur des formes.

  python tools/check_png.py [_arena.png]
  code de retour = nombre d'assertions non conformes.
"""
import os
import sys

NOVA_TOOLS = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                           "..", "..", "Nova", "tools"))
sys.path.insert(0, NOVA_TOOLS)
import nova_png_check as pc  # noqa: E402

DEFAULT_IMG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_arena.png")

# fmt: off
SPEC = [
    "size 960x540",
    "; --- le decor : ciel, lune en croissant, mur, tatami",
    "at 724,91 #f6f0d0",          # disque de la lune, cote eclaire
    "at 765,91 #161c3a",          # recouvrement qui taille le croissant
    "at 480,300 #232d5f",         # colline derriere le ring
    "at 480,500 #4e543a",         # tapis du ring
    "none #ff00ff 30",            # aucune couleur de debug n'a survécu au draw
    "; --- le HUD : deux barres ancrees aux bords exterieurs",
    "at 100,36 #eece5c",          # ruby a 52 % -> jaune
    "at 930,36 #60d070",          # jade a 93 % -> vert
    "at 300,36 #090b16",          # cadre du HUD (partie vide de la barre ruby)
    "at 444,26 #090b15",          # cadre du chrono
    "at 30,84 #30343e",           # pip de manche vide, a gauche
    "at 929,84 #30343e",          # pip de manche vide, a droite
    "any 448,28,512,54 #fafafa 60",   # les chiffres du chrono sont peints
    "any 8,514,130,536 #96a8be 70",   # le compteur de pas du bas d'ecran
    "; --- les deux combattants, en pose de garde et de coup",
    "bbox #d63e28 321,320,360,363 8 4",   # silhouette ruby
    "bbox #26b09c 403,360,436,397 8 4",   # silhouette jade
    "; --- l'ombre au sol doit exister sous les pieds, pas dans le vide",
    "any 300,440,460,470 #18141e 12",
]
# fmt: on


def main():
    chemin = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_IMG
    if not os.path.exists(chemin):
        print("PNG introuvable : %s" % chemin)
        return 1
    try:
        img = pc.Image(chemin)
    except pc.PngError as e:
        print("lecture impossible : %s" % e)
        return 1
    print("%s : %dx%d" % (os.path.basename(chemin), img.w, img.h))
    ok, bad = pc.run_checks(img, SPEC)
    print("verrou d'image : %d assertions conformes, %d non conformes" % (ok, bad))
    return bad


if __name__ == "__main__":
    sys.exit(main())
