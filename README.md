# FightDemo — jeu de combat sur le moteur Nova

Dossier d'exercice. **Ce n'est pas une partie de la livraison Nova** : le moteur
reste dans `Nova\`, rien ici n'est archivé, poussé ni posté. But : vérifier que
Nova suffit vraiment à écrire un jeu de combat complet, images et sons compris.

## Installer

`fight.au3` inclut le moteur par `#include "..\Nova\Nova.au3"`, et les trois
outils de `tools/` cherchent `Nova/tools/` au même endroit. La disposition
attendue est donc **deux dossiers côte à côte** :

```
Nova/          <- le moteur (le zip de livraison, décompressé puis renommé Nova)
FightDemo/     <- ce dossier
```

C'est la seule chose à respecter : ni édition de code, ni variable
d'environnement. Les images et les sons sont **dans** `assets/`, rien n'est
téléchargé au premier lancement.

```
"C:\Program Files (x86)\AutoIt3\AutoIt3.exe" fight.au3
```

## Jouer

| Touche | Action |
| --- | --- |
| ← → ou A D | avancer, reculer |
| J (ou N en AZERTY) | direct — rapide, peu de dégâts |
| K (ou M) | balayage — lent, porte plus loin |
| L ou ↓ | garde ; de face, le coup ne passe qu'un point d'usure |
| Espace, ↑ ou U | saut |
| Entrée / Espace / clic | démarrer le match, valider la manche |
| R | retour à l'écran-titre |
| Échap | quitter |

Manette : stick gauche pour se déplacer, A direct, X balayage, B garde, stick vers
le haut pour sauter, Start pour démarrer. Le match est au meilleur des trois
manches, le chrono par manche est de 60 s, les victoires et défaites sont écrites
dans `_arena_save.txt` et rappelées sur l'écran-titre.

## Les images et les sons sont fabriqués, pas empruntés

Aucun fichier téléchargé : les 6 PNG et les 8 WAV sortent de formules.

```
python tools/make_art.py
```

`tools/make_art.py` réutilise l'encodeur PNG du moteur (`Nova/tools/nova_make_art.py`),
donc la régie est identique à celle des tests du moteur : même graine, mêmes octets.
C'est ce qui permet de verifier l'image au pixel. Les feuilles de sprites font
48x64 par pose, 8 poses dans cet ordre — le jeu indexe cette liste, la changer
décale toutes les animations :

```
guard  guard2  step1  step2  punch  kick  block  hurt
```

## Vérification automatique

```
python tools/run_check.py
```

Le script cherche les deux interpréteurs aux emplacements d'installation
habituels. Si le vôtre est ailleurs — un x64 déarchivé dans un dossier Temp, une
clé USB — forcez `AUTOIT3_X86` et `AUTOIT3_X64` : un interpréteur introuvable
est annoncé, jamais simulé.

Trois choses d'un coup :

1. `fight.au3 /check` sur **x86** puis **x64**. Le jeu s'auto-joue : `_Nova_InputScript(1)`
   autorise l'injection, et `__Fight_Driver()` injecte les mêmes touches qu'un humain
   lirait. La montre logique est la seule horloge — la capture tombe au 420e pas,
   jamais au bout d'un delai reel.
2. Les deux captures sont comparees **octet pour octet**. Le code de sortie attend
   aussi que les deux combattants ont touche, que la vie de la CPU a baisse et que
   le match est bien en cours (`etat=2`).
3. `python tools/check_png.py` rejoue 17 assertions sur la capture : dimensions,
   couleur des deux barres de vie (52 % = jaune, 93 % = vert), cadres du HUD, pips
   de manche, chiffres du chrono, lune en croissant, tatami, ombre au sol, et les
   boites englobantes des deux silhouettes.

État vert actuel :

```
x86  sortie 0  images=337 pas=420 ips=58.4 vie1=52 vie2=93 frappe1=2 frappe2=6 etat=2 manche=1 temps=3281 capture=1
x64  sortie 0  images=390 pas=420 ips=56.9 vie1=52 vie2=93 frappe1=2 frappe2=6 etat=2 manche=1 temps=3281 capture=1
x64/x86  captures identiques octet pour octet : True
verrou d'image : 17 assertions conformes, 0 non conformes
verif : 0 echec(s)
```

Les chiffres `images=` different d'un lancer à l'autre : c'est le compteur de frames
peintes, donc le rythme reel de la machine. Tout le reste est verrouille. Aucun
nombre temps reel (IPS, position a la frame) n'est peint dans l'image capturee, sans
quoi le verrou d'image serait inutile.

## Ce que le jeu utilise dans Nova

Tuiles-collision (`_Nova_TileCreate` / `_Nova_TileDefine`), corps et physique
(`_Nova_BodyCreate` / `_Nova_BodyStep`), sprites par frame avec rotation et miroir
(`_Nova_ImagePart`), HUD independant de la camera (`_Nova_RectUI` / `_Nova_TextUI`),
seousse (`_Nova_Camera`), particules (`_Nova_ParticleEmit`), son positionnel et
hauteur (`_Nova_SoundPan` / `_Nova_SoundPitch` / `_Nova_SoundPlay`), musique en
boucle (`_Nova_MusicPlay`), manette (`_Nova_Pad*`), sauvegarde (`_Nova_Save*`),
aléatoire a graine (`_Nova_Random*` / `_Nova_Seed`) et capture (`_Nova_Capture`).

## L'archive du bonus

```
python tools/pack_demo.py
```

20 entrées sous une racine unique `FightDemo/` : le jeu, ce README, les 14
médias, les 3 outils, et `preview.png`. Les dates sont forcées à 1980-01-01, les
entrées triées, chaque entrée deflate, et `--verify` relit l'archive pour
certifier trois choses : contenu identique octet pour octet à celui du disque,
aucune entrée hors de la racine, aucun nom de poste dans les octets livrés.
`_arena.png` — la capture verrouillée — sort renommée en `preview.png` ; les
quatre `_arena_*` (sauvegarde, bilan brut, log) restent dehors.

## Limites connues

- Le jeu ne passe jamais `0` comme carte a `_Nova_BodyStep` : il construit une vraie
  carte de tuiles ($g_iMap, sol + deux murs) et s'en sert comme simple collision, ce
  dont il a besoin de toute facon pour les bords du ring. A l'ecriture de la demo,
  `0` etait promis par la doc du moteur mais ne deplacait rien ; c'est corrige dans
  Nova le 2026-11-05 (section 24 de `Nova/docs/technique.md`, 3 assertions de
  position en plus), et le jeu reste vert avec le moteur corrige.
- Les poses viennent de formules (`tools/make_art.py`), pas d'un generateur
  d'images : le service etait indisponible pendant la session. Contrepartie
  heureuse, la regie est reproductible au bit pres et les licences sont nulles.
- Ce qui est verifie par `run_check.py` = le chemin complet du jeu, entrees
  comprises, mais en mode injecte. Le clavier physique et la manette n'ont pas ete
  testes par la chaine : les assertions portent sur `/check`.

