#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""run_check.py - joue la démo toute seule, sur les deux interpreteurs.

  python tools/run_check.py            x86 et x64, puis le verrou d'image
  python tools/run_check.py --x86      un seul interpreteur

Les deux interpreteurs sont cherches aux emplacements d'installation habituels.
AUTOIT3_X86 et AUTOIT3_X64 forcent un chemin : c'est ce qu'il faut poser quand
l'x64 n'est pas installe mais dearchive ailleurs (un dossier Temp, une cle USB).

Le code de retour = nombre d'echecs (0 = la démo est verte).
"""
import filecmp
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.normpath(os.path.join(HERE, ".."))
JEU = os.path.join(RACINE, "fight.au3")


def interpreter(var, candidats):
    """Le chemin qui sera lance : la variable d'environnement, sinon le premier
    candidat installe, sinon le premier (pour que l'absence soit annoncee)."""
    force = os.environ.get(var)
    if force:
        return os.path.expandvars(force)
    for chemin in candidats:
        if os.path.isfile(chemin):
            return chemin
    return candidats[0]


X86 = interpreter("AUTOIT3_X86", [r"C:\Program Files (x86)\AutoIt3\AutoIt3.exe"])
X64 = interpreter("AUTOIT3_X64", [r"C:\Program Files\AutoIt3\AutoIt3_x64.exe",
                                  r"C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe",
                                  os.path.expandvars(
                                      r"%LOCALAPPDATA%\Temp\a3x64_p1\AutoIt3_x64.exe")])
SORTIE = os.path.join(RACINE, "_arena_out.txt")
IMAGE = os.path.join(RACINE, "_arena.png")


def lancer(exe, nom):
    if not os.path.isfile(exe):
        print("%-4s ABSENT : %s" % (nom, exe))
        return None
    for chemin in (SORTIE, IMAGE):
        if os.path.exists(chemin):
            os.remove(chemin)
    # /ErrorStdOut avant le script, /check apres : l'ordre inverse fait sortir
    # l'interpreteur 1 sans aucun message
    code = subprocess.run([exe, "/ErrorStdOut", JEU, "/check"], timeout=120).returncode
    bilan = ""
    if os.path.exists(SORTIE):
        bilan = open(SORTIE, encoding="utf-8").read().strip()
    print("%-4s sortie %d  %s" % (nom, code, bilan))
    if code != 0 and os.path.exists(IMAGE) is False:
        print("     aucune image capturee")
    return code


def main():
    largeurs = sys.argv[1:] or ["--x86", "--x64"]
    codes = {}
    if "--x86" in largeurs:
        codes["x86"] = lancer(X86, "x86")
    if "--x64" in largeurs:
        codes["x64"] = lancer(X64, "x64")
    echecs = sum(1 for c in codes.values() if c != 0)

    if len(codes) == 2 and codes["x86"] == 0 and codes["x64"] == 0:
        # l'engine promet les memes pixels sur les deux largeurs : la capture
        # de la de doit le prouver aussi, sinon le verrou d'image ne vaut rien
        x86 = IMAGE + ".x86.png"
        os.replace(IMAGE, x86)
        codes["x64"] = lancer(X64, "x64")
        if codes["x64"] == 0:
            identique = filecmp.cmp(x86, IMAGE, shallow=False)
            print("x64/x86  captures identiques octet pour octet : %s" % identique)
            if not identique:
                echecs += 1
        os.replace(x86, IMAGE)

    if os.path.exists(IMAGE):
        verrou = os.path.join(HERE, "check_png.py")
        echecs += subprocess.run([sys.executable, verrou, IMAGE]).returncode

    print("verif : %d echec(s)" % echecs)
    return 1 if echecs else 0


if __name__ == "__main__":
    sys.exit(main())
