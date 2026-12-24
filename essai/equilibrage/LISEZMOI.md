# Essai d'équilibrage (ne pas fusionner)

Cette branche sert à mesurer une proposition. Les réglages écrits dans le code iraient dans `data/`.

- `bot.tscn` : joue le chapitre 1 et construit toute l'usine possible. `PAS` = secondes par geste, `ROBOTS=0` = ouvriers seulement.
- `ret.tscn` : temps de retombée de la méfiance depuis 70 %, selon la taille de l'usine.
- `choc.tscn` : tout est détruit, zéro crédit, huit ouvriers : l'argent doit revenir.
- `goulot.tscn` : ce que rapporte un robot selon la machine où on le pose.
- `modele.py` : estimation des chapitres 2 à 6 (un calcul, pas le jeu).

Exemple : `PAS=8 godot --headless --path . res://essai/equilibrage/bot.tscn`
