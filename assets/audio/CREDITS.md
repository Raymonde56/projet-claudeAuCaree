# Sons et musiques : d'où ils viennent

Toutes les musiques et tous les sons de ce dossier sont fabriqués pour le jeu par les programmes de `source/`.
Rien ne vient d'un autre jeu ni d'un générateur d'audio par IA. Les relancer redonne les mêmes fichiers :

```
pip install numpy scipy mido
python assets/audio/source/sons.py [nom ...]
python assets/audio/source/musiques.py [titre usine village menace fin]
```

| Matière de départ | Usage | Licence | Source |
|---|---|---|---|
| MuseScore_General (Frank Wen, Michael Cowgill, S. Christian Collins et autres) | instruments des musiques | MIT | paquet Ubuntu `musescore-general-soundfont`, https://musescore.org |
| `misc_crow`, `perc_door`, `perc_till`, `drum_heavy_kick`, `drum_snare_soft` | corneilles, porte, tiroir-caisse, grosse caisse, caisse claire | CC0 | échantillons de Sonic Pi, issus de freesound.org (auteurs dans le fichier `copyright` du paquet `sonic-pi-samples`) |
| Tout le reste | machines, chocs, alertes, interface | créé pour le jeu | `source/atelier.py`, `source/sons.py` |

Crédit à garder dans le jeu publié (licence MIT) : « Instruments : MuseScore_General, licence MIT ».
