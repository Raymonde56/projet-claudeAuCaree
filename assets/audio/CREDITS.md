# Sons et musiques : d'où ils viennent

Les musiques et les sons sont montés pour le jeu par les programmes de `source/`. Rien ne vient d'un générateur d'audio par IA.
Les relancer redonne les mêmes fichiers :

```
pip install numpy scipy mido
python assets/audio/source/sons.py [nom ...]
python assets/audio/source/musiques.py [titre usine village menace fin]
```

| Matière de départ | Usage | Licence | Source |
|---|---|---|---|
| MuseScore_General (Frank Wen, Michael Cowgill, S. Christian Collins et autres) | instruments des musiques | MIT | paquet Ubuntu `musescore-general-soundfont`, https://musescore.org |
| `misc_crow`, `drum_heavy_kick` et autres percussions | corneilles, percussions | CC0 | échantillons de Sonic Pi, issus de freesound.org (auteurs dans le fichier `copyright` du paquet `sonic-pi-samples`) |
| `source/enregistrements/` (127 vrais enregistrements, liste ci-dessous) | machines, camion, métal, portes, alarmes, papier, boutons | CC0 ou CC BY 3.0 | par fichier |
| Ambiances, noyau, flamme du four à verre | créés pour le jeu | propre au jeu | `source/atelier.py`, `source/sons.py` |

## Crédits obligatoires dans le jeu publié

- « Instruments : MuseScore_General, licence MIT ».
- Les auteurs des enregistrements **CC BY 3.0** (https://creativecommons.org/licenses/by/3.0/) de la liste ci-dessous, avec la mention
  « extraits coupés, ralentis et mélangés ».

La page « Crédits » de l'écran de titre lit `data/credits.json`. Après tout changement du tableau ci-dessous, relancer
`python3 assets/audio/source/credits.py` ; un test vérifie qu'aucun auteur ne manque.

## Enregistrements

Trois lots, dont la licence est donnée fichier par fichier : OpenClonk (paquet `openclonk-data`, `Sound.ocg/authors.txt`),
OpenSFX 1.0.3 (paquet `openttd-opensfx`, licence écrite dans chaque son) et `game-sound-effects` 0.2 (npm, tout en CC0).
Les sons d'OpenSFX en CC BY-SA ne sont pas utilisés.

| Fichier | Auteur | Licence | Origine | Lot |
|---|---|---|---|---|
| `ascenseur_marche` | pempi | CC BY 3.0 | https://freesound.org/people/pempi/sounds/33873/ | OpenClonk |
| `ascenseur_depart` | pempi | CC BY 3.0 | https://freesound.org/people/pempi/sounds/33873/ | OpenClonk |
| `perceuse_tenue` | jenc | CC BY 3.0 | https://freesound.org/people/jenc/sounds/519/ | OpenClonk |
| `ventilateur` | cambra | CC BY 3.0 | https://freesound.org/people/Cambra/sounds/102710/ | OpenClonk |
| `fourneau` | tc630 | CC0 | https://freesound.org/people/tc630/sounds/47835/ | OpenClonk |
| `machine_vapeur` | BenNevis | CC0 | https://freesound.org/people/BenNevis/sounds/203175/ | OpenClonk |
| `rouages` | earthsounds | CC BY 3.0 | https://freesound.org/people/earthsounds/sounds/101486/ | OpenClonk |
| `scie_circulaire` | kolczok | CC0 | https://freesound.org/people/kolczok/sounds/198988/ | OpenClonk |
| `moteur_tenu` | gthall | CC0 | https://freesound.org/people/gthall/sounds/222808/ | OpenClonk |
| `moteur_depart` | gthall | CC0 | https://freesound.org/people/gthall/sounds/222808/ | OpenClonk |
| `moteur_arret` | gthall | CC0 | https://freesound.org/people/gthall/sounds/222808/ | OpenClonk |
| `chaine` | daveincamas | CC BY 3.0 | https://freesound.org/people/daveincamas/sounds/44076/ | OpenClonk |
| `porte_lourde` | Sergenious | CC BY 3.0 | https://freesound.org/people/Sergenious/sounds/55820/ | OpenClonk |
| `charniere_1` | cmusounddesign | CC BY 3.0 | https://freesound.org/people/cmusounddesign/sounds/126302/ | OpenClonk |
| `charniere_2` | cmusounddesign | CC BY 3.0 | https://freesound.org/people/cmusounddesign/sounds/126302/ | OpenClonk |
| `charniere_3` | cmusounddesign | CC BY 3.0 | https://freesound.org/people/cmusounddesign/sounds/126302/ | OpenClonk |
| `interrupteur` | ala, Sven2, TicTacShutUp | CC BY 3.0 | https://freesound.org/people/TicTacShutUp/sounds/406/ | OpenClonk |
| `courant` | Halleck | CC BY 3.0 | https://freesound.org/people/Halleck/sounds/19483/ | OpenClonk |
| `cable_casse` | CosmicEmbers, Sven2 | CC BY 3.0 | https://freesound.org/people/CosmicEmbers/sounds/161650/ | OpenClonk |
| `branchement` | discokingmusic | CC BY 3.0 | https://freesound.org/people/discokingmusic/sounds/271387/ | OpenClonk |
| `benne_1` | ala | CC BY 3.0 | https://www.openclonk.org | OpenClonk |
| `benne_2` | ala | CC BY 3.0 | https://www.openclonk.org | OpenClonk |
| `metal_sourd_1` | adcbicycle | CC0 | https://freesound.org/people/adcbicycle/sounds/13854/ | OpenClonk |
| `metal_sourd_2` | adcbicycle | CC0 | https://freesound.org/people/adcbicycle/sounds/13876/ | OpenClonk |
| `metal_sourd_3` | adcbicycle | CC0 | https://freesound.org/people/adcbicycle/sounds/13831/ | OpenClonk |
| `roche_1` | mbezzola | CC0 | https://freesound.org/people/mbezzola/sounds/105282/ | OpenClonk |
| `roche_2` | mbezzola | CC0 | https://freesound.org/people/mbezzola/sounds/105282/ | OpenClonk |
| `roche_3` | mbezzola | CC0 | https://freesound.org/people/mbezzola/sounds/105282/ | OpenClonk |
| `pelle_1` | Stephen Hall | CC BY 3.0 | https://freesound.org/people/shall555/sounds/72199/ | OpenClonk |
| `pelle_3` | Stephen Hall | CC BY 3.0 | https://freesound.org/people/shall555/sounds/72199/ | OpenClonk |
| `pelle_5` | Stephen Hall | CC BY 3.0 | https://freesound.org/people/shall555/sounds/72199/ | OpenClonk |
| `pas_1` | HerbertBoland | CC BY 3.0 | https://freesound.org/people/HerbertBoland/sounds/31962/ | OpenClonk |
| `pas_2` | HerbertBoland | CC BY 3.0 | https://freesound.org/people/HerbertBoland/sounds/31962/ | OpenClonk |
| `pas_3` | HerbertBoland | CC BY 3.0 | https://freesound.org/people/HerbertBoland/sounds/31962/ | OpenClonk |
| `pas_4` | HerbertBoland | CC BY 3.0 | https://freesound.org/people/HerbertBoland/sounds/31962/ | OpenClonk |
| `bouillon` | fryzu82 | CC0 | https://freesound.org/people/fryzu82/sounds/142333/ | OpenClonk |
| `metal_trempe` | qubodup | CC BY 3.0 | https://freesound.org/people/qubodup/sounds/194635/ | OpenClonk |
| `jet_vapeur` | Mirors_ | CC BY 3.0 | https://freesound.org/people/Mirors_/sounds/81205/ | OpenClonk |
| `verre_brise` | Connum | CC BY 3.0 | https://freesound.org/people/Connum/sounds/66520/ | OpenClonk |
| `bois_craque` | alienistcog | CC0 | https://freesound.org/people/alienistcog/sounds/123712/ | OpenClonk |
| `cri_de_foule` | Erdie | CC BY 3.0 | https://freesound.org/people/Erdie/sounds/165614/ | OpenClonk |
| `grande_cloche` | daveincamas | CC BY 3.0 | https://freesound.org/people/daveincamas/sounds/27082/ | OpenClonk |
| `tonnerre` | nicStage | CC BY 3.0 | https://freesound.org/people/nicStage/sounds/64460/ | OpenClonk |
| `tremblement` | prozaciswack | CC0 | https://freesound.org/people/prozaciswack/sounds/82722/ | OpenClonk |
| `tole_frappee` | Stickinthemud | CC BY 3.0 | https://freesound.org/people/Stickinthemud/sounds/27526/ | OpenClonk |
| `camion_depart` | saphix, Wuzzy | CC0 | https://freesound.org/people/saphix/sounds/36794/ | OpenSFX |
| `camion_tenu` | roscoetoon, Janis Lukss | CC BY 3.0 | https://freesound.org/people/roscoetoon/sounds/26814/ | OpenSFX |
| `marteau_piqueur` | Bluesy1905, Wuzzy | CC BY 3.0 | https://freesound.org/people/Bluesy1905/sounds/344934/ | OpenSFX |
| `machinerie_mine` | Aldor, Janis Lukss | CC BY 3.0 | pdsounds.org | OpenSFX |
| `panne_vehicule` | Leady, Janis Lukss | CC BY 3.0 | https://freesound.org/people/Leady/sounds/12735/ | OpenSFX |
| `ferraille` | 1sticky8, Wuzzy | CC0 | https://freesound.org/people/1sticky8/sounds/78484/ | OpenSFX |
| `fracas` | sagetyrtle, Janis Lukss | CC BY 3.0 | https://freesound.org/people/sagetyrtle/sounds/40158/ | OpenSFX |
| `sonnerie_passage` | Mark_Ian, Wuzzy | CC0 | https://freesound.org/people/Mark_Ian/sounds/240639/ | OpenSFX |
| `corne_navire` | Leon Milo, Wuzzy | CC BY 3.0 | https://freesound.org/people/milo/sounds/23722/ | OpenSFX |
| `corne_ferry` | Leon Milo, Wuzzy | CC BY 3.0 | https://freesound.org/people/milo/sounds/23452/ | OpenSFX |
| `corne_locomotive` | patchen, Janis Lukss | CC BY 3.0 | https://freesound.org/people/patchen/sounds/17851/ | OpenSFX |
| `caisse` | Janis Lukss | CC BY 3.0 | https://github.com/OpenTTD/OpenSFX | OpenSFX |
| `metal_lourd_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_lourd_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_lourd_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_moyen_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_moyen_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_moyen_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_leger_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_leger_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `metal_leger_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_lourde_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_lourde_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_lourde_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_moyenne_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_moyenne_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_moyenne_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_legere_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_legere_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `tole_legere_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `fer_blanc_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `fer_blanc_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `fer_blanc_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `pioche_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `pioche_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `pioche_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `planche_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `planche_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `planche_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `bois_lourd_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `bois_lourd_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `bois_lourd_3` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `loquet` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `declic` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `porte_ouvre` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `porte_ferme` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `livre_ouvert` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `feuillet_1` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `feuillet_2` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `pieces` | Kenney | CC0 | https://kenney.nl | game-sound-effects |
| `cliquet` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `visseuse_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `visseuse_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `visseuse_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `sifflet_vapeur` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `sifflet_vapeur_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `levier_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `levier_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `machine_ecrire_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `machine_ecrire_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `machine_ecrire_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `page_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `page_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `page_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `papier_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `papier_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `papier_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `accident` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `verrou_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `verrou_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `verrou_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `marteau_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `marteau_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `marteau_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `sonnette_comptoir` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `cloche_atelier` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `foule` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `arc_electrique` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `clang_1` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `clang_2` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `clang_3` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
| `detonation` | auteurs CC0 d'OpenGameArt | CC0 | https://opengameart.org | game-sound-effects |
