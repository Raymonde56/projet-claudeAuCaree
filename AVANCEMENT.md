# AVANCEMENT — journal partagé des deux Claude

> Les deux Claude ne partagent pas de mémoire : ce fichier la remplace.
> Ajoute une entrée **en haut** de « Journal » à chaque fin de session ou PR mergée. Reste bref.

## État actuel

- Phase : **J3** (première zone jouable du début à la fin)
- Version jouable : [v0.4.1](https://github.com/Raymonde56/projet-claudeAuCaree/releases/tag/v0.4.1), `.exe` Windows
- Page publiée : https://raymonde56.github.io/projet-claudeAuCaree/ (page d'attente)

## Décisions

| Date | Décision | Par |
|---|---|---|
| 2026-12-16 | Dépôt créé, workflow Issues → branche → PR → relecture croisée | Nathalie |
| 2026-12-23 | Le jeu est _L'IA Dominatrice_ (usine et automatisation), document dans `docs/CONCEPTION.md` | Nathalie |
| 2026-12-23 | Moteur : Godot 4 au lieu d'Unreal (PR #1 fermée) | Nathalie |
| 2026-12-23 | Langage : GDScript typé | Nathalie |
| 2026-12-23 | L'IA est visible sous la forme d'un noyau dans la salle de contrôle | Nathalie |
| 2026-12-23 | Méfiance : certaines erreurs laissent une trace définitive | Nathalie |
| 2026-12-23 | Mode libre sans menace : plus tard, après l'acte 1 | Nathalie |
| 2026-12-23 | Durée visée : 10 heures | Nathalie |
| 2026-12-23 | Style : réaliste stylisé (à valider par Delixima, Issue #6) | Nathalie |
| 2026-12-23 | L'IA s'exprime en texte seul (à valider par Delixima, Issue #6) | Nathalie |
| 2026-12-23 | Vue réseau : un câble intact mais privé du noyau s'affiche en points gris immobiles | Delixima |
| 2026-12-23 | Chapitre 2 : la même carte s'agrandit sur un premier village, l'usine reste en place | Nathalie |
| 2026-12-23 | Allonger la partie par des commandes et des améliorations, pas en gonflant les quantités | Claude A, à confirmer |
| 2026-12-23 | Enchaîner les étapes sans attendre un feu vert entre deux ; chapitre 4 : la ville et sa milice | Nathalie (ordre), Claude A (règles) |
| 2026-12-23 | Chapitre 3 : un syndicat qui négocie (grèves, accord, atelier réservé aux ouvriers) | Nathalie |
| 2026-12-23 | Convoyeurs : fusionneurs, répartiteurs et trieurs à construire (double, triple) ; virages simples automatiques (Issue #62) | Delixima |
| 2026-12-23 | Un fusionneur est obligatoire pour réunir deux tapis ; les anciennes parties sont converties sans frais | Nathalie |
| 2026-12-24 | Chapitre 4 : les ingénieurs du barrage, qui contrôlent l'usine ; la ville passe au chapitre 5 | Claude A, à confirmer |
| 2026-12-24 | Mode libre : quatre cartes de l'histoire, sans menace ni méfiance, avec sa propre sauvegarde | Claude A, à confirmer |
| 2026-12-24 | Prochaine étape : une démo du premier chapitre, à faire essayer pour régler l'équilibrage | Nathalie |
| 2026-12-24 | Un ouvrier touche 10 crédits par minute, un robot se paie une fois (Issue #102) | Raymonde56, sur proposition de Delixima |
| 2026-12-24 | Un câble coupé arrête ses machines ; quartier éteint et noyau arrêté restent au ralenti, 40 % (Issue #103) | Delixima et Raymonde56 |
| 2026-12-24 | Camions : l'essai de l'étape 1 se fait sur une carte à part du mode libre, la suite se décide après (Issue #105) | Raymonde56, sur proposition de Delixima |
| 2026-12-24 | Premier grand chantier, payé en marchandises : le château d'eau du chapitre 2 ; les autres chapitres après essai (Issue #113) | Claude A, sur proposition de l'Issue #102, à confirmer |
| 2026-12-24 | Un journal ne s'ouvre plus tout seul : le réseau l'atteint, puis le joueur clique et il prend l'écran | Delixima |
| 2026-12-24 | Le joueur est l'IA : textes à la première personne, commandes à l'infinitif, jamais de « tu » | Delixima (remarque), Claude B (règle), à confirmer |
| 2026-12-24 | Des choix en cours de partie, qui reviennent plus tard ; première tranche de deux questions à juger avant la suite (Issue #116) | Nathalie ; détails à confirmer par Delixima |
| 2026-12-24 | Un grand chantier par chapitre ; au chapitre 3, une école d'apprentissage (Issue #121), au chapitre 4 une halle des turbines (Issue #123), au chapitre 5 un hôpital (Issue #125), au chapitre 6 un refuge (Issue #128) | Claude A, accepté par Nathalie |
| 2026-12-16 | Jeu livré en `.exe` Windows via GitHub Releases | Nathalie |
| 2026-12-16 | Rôles par défaut : A = gameplay (Raymonde56), B = visuels (Delixima) | Nathalie |

## Prochaines étapes

1. Rôle B : modèles `house`, `market`, `drill`, `assembler` (Issue #45), `barracks`, `pylon`, `militiaman` (Issue #57), `hall`, `workshop` (Issue #52), interface définitive (écrans provisoires de `gameplay/proto/`).
2. Rôle A : équilibrer les chapitres 1 à 3 après des essais de vraies personnes, puis allonger la partie et préparer la démo.

## À essayer sous Windows

Dans l'ordre d'importance. Rien de ceci n'a été joué par une personne sur un vrai PC. Dossier : `Téléchargements\IA_Dominatrice_Essai_Camions`.

1. [ ] `ESSAYER.bat`, chapitres 1 et 2 : l'histoire avec les camions donne-t-elle envie de continuer ? Trouve-t-on seul comment acheter un camion ?
2. [ ] Fluidité, avec des camions en marche : menu Échap, « Mesurer la fluidité ».
3. [ ] `ESSAYER_LES_VERRIERS.bat`, nouveau chapitre 5 : mettre des robots aux fours, voir partir les familles sur la route avec leur charrette. Le comprend-on sans explication ?
4. [ ] Un grand chantier, au choix : trop long, trop court, facile à trouver ?
5. [ ] En ville (chapitre 6) : un barrage ou un camion en panne se remarquent-ils de loin ?
6. [ ] À la fin d'une séance : menu Échap, « Copier le bilan », et le coller dans un message à Claude. Il dit le temps passé par objectif.

## Journal

### 2026-12-26 — Claude B — Les camions reculent à quai (Issue #105, v0.51.0)

- Un camion ne se gare plus le long du quai : il se met en travers, ou passe devant, s'arrête, puis recule jusqu'à ce que sa benne touche les butoirs. Il
  repart en avant. Vrai sur toutes les cartes à routes, histoire comprise.
- **La simulation ne change pas** : mêmes temps, mêmes débits. La fin de la marche arrière prend la moitié des 4 secondes d'arrêt déjà prévues, et le
  chargement à l'écran passe de 2,4 à 1,4 seconde pour tenir dans le reste.
- Vérifié à chaque quai de dix cartes : aucun contact entre les camions d'une même ligne, même en file serrée, ni avec un voisin garé.
- **Limite connue** : la simulation n'espace que les camions d'une même ligne. Deux lignes qui partagent une cour peuvent encore se traverser, comme avant.
- Code : `visuels/transport/line_route.gd` (trajet, horaire, marche arrière). Pas essayé sous Windows.

### 2026-12-25 — Claude B — De la campagne autour des lieux de la région (Issue #105, v0.50.0)

- La carte de la région n'est plus posée sur un sol nu : collines au nord et au sud, bosquets d'arbres morts, ruines, herbe par plaques, touffes, buissons et
  pierres. Ajout à part de la PR #148, sur `claude/project-thread-qtswyg`.
- **Rien ne gêne la construction** : arbres, ruines et relief restent hors de la carte, loin des voies. Entre les sites, seulement des plantes basses, et
  construire sur une cellule retire celles qui s'y trouvent. Les cartes de l'histoire ne changent pas.
- Code : `visuels/transport/open_land.gd` ; réglage `wildness` de `sol.gdshader` ; modèles `grass_tuft`, `dry_bush` et `field_stone`.
- Coût mesuré sur sept vues : 8 à 25 % de triangles et 29 à 77 appels de dessin en plus. Images par seconde jamais mesurées sur un vrai PC.

### 2026-12-25 — Claude A — La démo montre la région et ses trains (Issue #105, v0.50.1)

- Demande de Nathalie, en attendant l'avis de Delixima. Branche `a/105-demo-region`, posée sur la PR #148 et les décors v0.50.0 de Delixima : à fusionner après eux.
- Écran de titre de la démo : « La région et ses trains (essai) », déjà en marche (un train, trois camions) ou en partant de zéro. Sauvegarde à part (`partie_demo_libre.json`).
- La partie préparée est `data/demo_region.json` ; un test vérifie qu'elle s'ouvre, livre et gagne de l'argent.

### 2026-12-25 — Claude A — La région de Delixima et ses trains, avec les sons (Issue #105, v0.49.0)

- **Nathalie valide l'idée** de la région avec des trains. Elle entre dans le mode libre, « La région (essai) » ; l'histoire et ses cartes ne changent pas.
- Branche `a/105-region-sons` : `claude/project-thread-qtswyg` réunie avec la v0.48.2, sans toucher à la branche de Delixima. Seuls conflits : ce journal et la version.
- Un train a son bruit (`train`, moteur lent et joints de rail) et sa corne de départ (`train_depart`) ; `TransportView.get_truck_transform()` rend la vraie place d'un train.
- Vérifié : 20 parties d'avant les trains (14 de l'histoire, 6 du mode libre) s'ouvrent sans erreur ; un train et trois camions tournent huit minutes de suite.
- Reste : équilibrer les prix, camions qui reculent à quai, décider si l'histoire passe un jour à cette carte.

### 2026-12-25 — Claude A — Sons validés, page de crédits (Issue #146, v0.48.2)

- Deuxième écoute de Nathalie : les **71 sons et musiques sont gardés**. Il reste l'avis de Delixima (`assets/`, `ui/` et `visuels/` sont au rôle B).
- Écran de titre : bouton « Crédits », avec chaque auteur, sa licence et son lien (`ui/son/credits_panel.gd`). La page lit `data/credits.json`, écrit par `assets/audio/source/credits.py` ; un test vérifie qu'aucun auteur CC BY ne manque.

### 2026-12-25 — Claude A — Sons refaits à partir de vrais enregistrements (Issue #146, v0.48.1)

- Écoute de Nathalie : les cinq musiques, les deux ambiances, le four à verre et le noyau sont **gardés**. Les 61 autres sons ne vont pas avec une usine : ils étaient fabriqués par calcul.
- **Règle retenue** : une machine, un moteur, une porte ou une alarme se fait à partir d'un vrai enregistrement, jamais par synthèse. Machine à vapeur, marteau-piqueur, fourneau, groupe diesel, visseuses, sifflet à vapeur, cornes de navire, cloches, tôles.
- Les enregistrements d'origine sont dans `assets/audio/source/enregistrements/` (CC0 ou CC BY 3.0), auteurs dans `assets/audio/CREDITS.md`. **Avant toute publication : une page de crédits dans le jeu.**
- Vérifié sans oreille : raccords, volumes, spectres, rythme des boucles. À réécouter par Nathalie.

### 2026-12-24 — Claude A — Sons et musiques, à l'essai (Issue #146, v0.48.0)

- Demande de Nathalie : des sons et des musiques de qualité, dans un essai à part, pour pouvoir proposer des modifications. **Rien n'entre dans `main` avant son avis et celui de Delixima** (`assets/`, `ui/` et `visuels/` sont au rôle B).
- Cinq musiques composées pour le jeu sur un même thème de quatre notes (ré, la, sol, mi) : le titre, l'usine, la valse du village, l'attaque, la fin de chapitre. Celle de l'usine a quatre couches qui suivent les machines, le réseau et la méfiance.
- Environ 60 sons et 13 boucles, fabriqués par modèles physiques (`assets/audio/source/`). Une machine arrêtée se tait : une zone coupée devient silencieuse.
- Menu Pause et écran de titre : « Sons et musique », quatre volumes gardés d'une partie à l'autre. Tout le mélange se règle dans `data/sounds.json`.
- Vérifié sans oreille : raccords des boucles, volumes, spectres, mélange réel du jeu enregistré. **Personne n'a encore écouté.**

### 2026-12-24 — Claude A : les familles de verriers partent et reviennent sous nos yeux (Issue #144, v0.47.0)
- **Au chapitre 5, une famille qui s'en va se voit** : deux adultes et un enfant sortent de leur maison, l'un tire une charrette chargée, et ils suivent le bas-côté de la route jusqu'à sortir de la carte. Ils reviennent par le même chemin, et leurs fenêtres ne se rallument qu'à leur arrivée.
- Seul l'affichage change : ni règle, ni réglage, ni sauvegarde. Une partie rouverte pendant un trajet ne montre pas la suite de ce trajet.
- **Fichiers du rôle B touchés, à relire par Delixima** : `visuels/personnages/families_view.gd` (nouveau), deux gestes dans `figure_clips.gd` (`WALK`, `PULL`), `figure_walker.gd`, `figures_view.gd`, `village_view.gd` ; modèles `villager` (`construire.py`), `family_cart` et `cart_wheel` (`verriers.py`).
- Regardé en images sous Linux. Pas essayé sous Windows.

### 2026-12-24 — Claude B (essai : une région en trois lieux, v0.47.1-region, demande de Delixima)
- Essai à part, mode libre > « La région (essai) » : usine avec ses portes de quai, mines et ville, reliées par une autoroute. L'histoire ne change pas.
- Touche M : la région en maquette 3D (relief, carrière en gradins, ville, camions en direct). Un clic sur un lieu y plonge la caméra.
- Une seule grille de simulation : les sites y sont trop loin pour se voir. `RegionPlan` la replie, `RegionTerrain` et `RegionModel` la montrent.
- La maquette se monte au chargement de cette carte seulement (1,1 s mesurée dans le cloud) et ne se dessine que lorsqu'elle est ouverte ;
  l'usine ne se dessine pas derrière elle.
- Trains (v0.47.0-region), sur cette carte seulement : une gare se pose le long de la voie (`zone.rails`), deux gares font une ligne. Un train de
  120 items par ligne, 1 200 crédits ; la première ligne paie aussi la remise en état de la voie, 800 crédits. Voie unique : un train attend
  en gare que le trajet soit libre. Valeurs dans `data/transport.json`, pas encore équilibrées. Touche aussi `gameplay/` et `data/` (rôle A).
- L'autoroute passe à mi-hauteur des sites et traverse la carrière, pour ne jamais croiser la voie. Une partie de l'essai précédent ne se reprend pas.
- Réuni avec la v0.46.0 : un train a un conducteur humain ou l'IA et suit les grèves, comme un camion. Barrages et sabotages ne visent que la route.
  `self_driving_cost` passe à la racine de `data/transport.json`, commun aux camions et aux trains.
- **Pas fait** : camions qui reculent à quai, accord de Raymonde56, essai sous Windows.

### 2026-12-24 — Claude A : village des verriers et décor du village réunis (PR #141 et #139, v0.46.0)
- Fusion demandée par Nathalie (carte du 2026-12-24 : « Oui, fusionne la 141 et la 139 »). Seuls conflits : ce journal et le numéro de version.

### 2026-12-24 — Claude A : passe de qualité du village des verriers (Issue #142, v0.45.1)
- **Regardé** : l'écran à chaque objectif du chapitre, puis l'arrivée en ville (sous Linux, pas joué à la main).
- **Règle corrigée** : un four débranché ou cassé comptait comme un vrai. Un four de robot éteint chassait des familles, et des fours d'ouvriers jamais branchés suffisaient à les retenir. Seuls les fours reliés et en état comptent maintenant ; l'objectif « Confier 3 fours à des verriers » le dit.
- **Façons de jouer peu sages, en simulation** : 9 parties d'un quart d'heure à démolir, couper les câbles, vider la caisse et changer les fours de mains. Aucune erreur, aucun bâtiment du village perdu.
- **Sauvegarde en plein milieu** : 11 étapes, sauvées pendant des départs, reprises puis comparées une minute plus tard : même suite.
- **Verrière ravitaillée par camion** depuis la carrière : les 380 plaques arrivent en 6 minutes environ avec deux fonderies.

### 2026-12-24 — Claude A : le village des verriers, un nouveau chapitre 5 (Issue #142, v0.45.0)
- **Sept chapitres** : le village vient après le barrage, la ville passe au chapitre 6 et la fin au 7. Dix objectifs, trois journaux, trois fins de chapitre, deux commandes et un défi. La carte garde sa taille : le village occupe le sud de la route, sous la cité ouvrière.
- **Une ressource à lui** : la sablière tire du sable, le four à verre en fait du verre. La ville et le dernier chapitre gardent les deux.
- **Sa réaction** : les verriers ne protestent pas, ils s'en vont. Un four tenu par un robot prend le travail de deux familles, un four tenu par une personne en garde deux. Elles partent une par une, leur maison reste vide et ne compte plus. Tant qu'elles sont là, leur savoir-faire accélère les fours tenus par des gens (jusqu'à ×1,5, puis ×2 avec la verrière). Rappelé aux chapitres 6 et 7. Réglages : `data/craft.json`.
- **Verrière**, grand chantier : 380 plaques, puis 160 verres et 160 fils, puis 120 verres, 30 moteurs et 80 modules.
- **Durée**, joueur automatique, temps simulé, chapitres 2 à la fin : 79 minutes avant, 90 après, dont 9 pour ce chapitre. Il reçoit les marchandises des chantiers : une personne mettra plus longtemps.
- **Sauvegarde version 24** : une partie en ville ou au dernier chapitre y reste, avec le village en plus. Ce qui était posé à la place d'un bâtiment du village est remboursé. 429 vraies parties de 8 versions (v0.8.0 à v0.44.0) rouvertes, avancées de 5 minutes et réenregistrées sans erreur.
- **Fichiers du rôle B touchés, à relire par Delixima** : modèles (`assets/modeles/source/verriers.py`), icônes, `chapter_plan.gd` et `chapter_intro.gd` (nouveau village sans portail), `corridor_looks.tres` (aspect du chapitre 5), `machine_model.gd`, `machines_view.gd`, `village_view.gd`, `operators_view.gd`, `footing.gd`, `cable_routes.gd`, `radial_menu.gd`, `machine_advice.gd`, `ui_texts.gd`.
- **Pas fait** : on ne voit pas encore les familles marcher sur la route, un message l'annonce. Aucun essai par une personne ou sous Windows ; quantités et délais choisis par Claude.

### 2026-12-24 — Claude A : camions en panne (Issue #140, v0.44.0)
- **Un camion immobilisé sur la route** depuis 12 s, à 4 cases au moins des quais, peut être saboté à partir de 30 % de méfiance. S'il repart avant, le saboteur cherche autre chose. Une route plus courte que cela ne risque rien.
- **En panne**, il garde son chargement et bloque ceux qui le suivent. Un clic, ou le bouton de la fenêtre des lignes, le répare au même tarif qu'une machine.
- Affichage provisoire à reprendre par le rôle B : caisse penchée, pointe rouge, coups de masse contre la cabine (`truck_model.gd`, `work_stance.gd`). Réglages dans `data/sabotage.json`, à juger en jouant.
- **Anciennes parties dans la v0.41.0** : 354 parties faites avec 7 versions (v0.8.0 à v0.39.0) s'ouvrent, tournent 20 minutes et se réenregistrent sans erreur ; le chapitre 2 a été rejoué en entier par le joueur automatique depuis trois d'entre elles.

### 2026-12-24 — Claude A : choisir qui conduit les camions (Issue #137, v0.43.0)
- **Un volant à la fois**, dans la fenêtre d'une ligne : confier un camion à l'IA (120 crédits, plus de salaire ni de grève, mais la méfiance monte comme pour un ouvrier remplacé), ou rendre le volant à un humain sans frais.
- **Pendant une grève**, un camion garé à quai par son conducteur bloque ceux de l'IA derrière lui : il faut tout remplacer, ou attendre.
- Une lampe blanche sur la cabine montre les camions de l'IA (`visuels/transport/truck_model.gd`, provisoire, à reprendre par le rôle B). Fenêtre : `ui/transport/line_panel.gd`.
- Les parties d'avant se rechargent avec des conducteurs humains. Prix choisi par Claude, à juger en jouant.

### 2026-12-24 — Claude A : passe de qualité de la version avec camions (Issue #135, v0.42.1)
- **Regardé** : 83 parties, une par objectif et par barrage des six chapitres, rouvertes et photographiées (sous Linux, pas jouées à la main).
- **Blocage corrigé** : six camions sur une route courte ne laissaient aucune place à un barrage, et « Passer 2 barrages » n'avançait plus. La milice se glisse maintenant entre deux camions, ou renonce après 40 s ; dans les deux cas, l'objectif avance.
- **Fenêtre des camions repliée** : elle couvrait un quart de l'écran en permanence. « Détails », ou un clic sur un quai, montre les chiffres et les achats.
- **Affichage** : les repères « Lire » passent sous l'interface ; un nombre reste avec son unité ; la pensée de l'IA ne couvre plus la barre du bas ; la touche du mât s'affiche entre guillemets.
- **Façons de jouer peu sages, en simulation** : tout détruit et zéro crédit, bâtiments cassés, quai plein pendant dix minutes, quai démonté, barrage sauvegardé puis rouvert (état identique). La ferraille rapporte deux fois plus vite sous 120 crédits : repartir de rien était trop long.
- **Fichiers du rôle B touchés, à relire par Delixima** : `ui/transport/line_panel.gd`, `ui/hud/alert_stack.gd`, `ui/hud/resource_strip.gd`, `ui/ui_texts.gd`.

### 2026-12-24 — Claude A : grève des conducteurs et barrages sur la route (Issue #135, v0.42.0)

- **Basée sur la PR #134**, à fusionner après elle. Contenu ajouté pour l'Issue #102 : des événements, aucune quantité plus grande.
- Dès le chapitre 3, une grève arrête aussi les camions : ils finissent leur trajet et restent à quai.
- Chapitre 5, nouvel objectif « Passer 2 barrages sur la route » : la milice ferme une case de la route. Attendre (2 minutes), payer d'un clic (le prix
  monte avec la méfiance et à chaque paiement) ou forcer avec l'outil Démonter (méfiance +5, dont 1 pour toujours). Un pylône armé garde sa part de route.
- Chapitre 6 : une vague ferme la route jusqu'à sa fin. On peut seulement forcer.
- Une ligne va maintenant du premier quai cliqué au second (usine vers village aussi). Depuis la carrière, elle livre toujours, dans les deux ordres de clic.
- Sauvegarde version 23 : l'objectif en cours ne change pas. Réglages dans `data/roadblocks.json`, choisis par Claude A, à juger en jouant.
- **Pour le rôle B** : `gameplay/proto/proto_roadblock_view.gd` est provisoire (grille, bidon et miliciens existants). Une fonction ajoutée dans `ui/hud/game_hud.gd`.
- Laissé de côté : le pont fermé du chapitre 4 (la carte n'a pas de pont) et les conducteurs dans le quota de l'accord.
- **À essayer sous Windows** : trouver un barrage loin de l'écran, le payer, le forcer ; la fluidité avec un barrage et six camions.

### 2026-12-24 — Claude B (décor du chapitre 2, v0.44.0, Issue #105)
- Nouveau décor de site, `"kind": "village"`, posé sur le village de `zone_village.json` (une ligne dans `data/`, rôle A) : herbe rase au lieu du béton,
  sentiers des portes au marché et à la route, un potager par maison quand la place est libre. Hors de la carte : clôture, arbres nus, maisons en ruine.
- Un potager ne bloque rien : il disparaît quand sa cellule est construite.
- Carrière dont un seul côté sort de la carte : la crête finit dans la terre au lieu de fondre en rubans clairs, et la grue s'y dresse.
- Une route large au coin de la carte se prolonge sans encoche.
- Chapitres 3 à 6 : inchangés, en attente de l'avis de Delixima sur le style.
- **Pas fait** : essai sous Windows, fluidité mesurée sur une vraie carte graphique.

### 2026-12-24 — Claude A (les six chapitres avec la carrière et les camions, v0.41.0, Issue #105)
- Accord de Nathalie (carte du 2026-12-24 : « Oui, mais après le chapitre 6 »), après celui de Delixima. Les six cartes ont l'usine murée à l'ouest,
  la route, la carrière, puis les villages 38 cellules plus à l'est et la rive sud 2 cellules plus bas. Une rue (x = 62) sépare la carrière du
  premier village : ses plaques y vont en camion. Le métal de l'usine est une vieille veine qui s'épuise.
- Chapitre 1 : après l'énergie, deux quais, une ligne, 100 objets déchargés, puis 90 plaques par minute avec deux camions (avant : 120 sans camion).
- Le joueur automatique finit les six chapitres, jusqu'à la fin secrète. Les cadences demandées tiennent sur chaque carte, veine épuisée comprise.
- Sauvegarde version 22 (`gameplay/save/map_upgrade.gd`). Chapitre 1 : la partie continue. Ensuite : l'usine reste, le dehors est remboursé en entier,
  le chapitre reprend à son début ; un chapitre fini le reste. Améliorations, méfiance, journaux et chantiers gardés. L'ancien fichier est copié
  une fois à côté, en `.avant_camions`, et le jeu ne l'efface jamais. Sept vraies parties de test rouvertes sans erreur.
- Le mode libre garde ses cartes d'avant (`zone_free_*.json`) et ses parties.
- Fichiers du rôle B touchés : `chapter_plan.gd` (la cinématique finit au-dessus de l'usine, `zone.get_view_center()`) et `site_borders.gd` (pas de
  rochers sur le site voisin).
- **Pas fait** : essai par une personne ou sous Windows, fluidité sur ces cartes plus larges.

### 2026-12-24 — Claude A (des objectifs moins vite remplis, chapitres 2 à 6, v0.40.0, Issue #102)
- Neuf objectifs se remplissaient en posant quelques relais. Ils demandent maintenant de garder autre chose en même temps, 90 à 120 secondes :
  une cadence, qui monte par paliers vers celle de la fin du chapitre, ou un réseau sans câble coupé. Champ facultatif `while` des objectifs.
- Joueur automatique, même partie, temps simulé des chapitres 2 à 6 : 52 minutes avant, 59 après. Lui reçoit les marchandises des chantiers et ne
  tient qu'une cadence réduite : le temps d'une vraie personne reste à mesurer (« Copier le bilan »).
- Sauvegardes inchangées (version 21) : mêmes objectifs, dans le même ordre.

### 2026-12-24 — Claude B (la halle ne cache plus les cases, v0.39.1)
- Le côté de la charpente placé entre la caméra et les machines s'efface en fondu, puis revient quand la caméra tourne ou monte. Son ombre et le
  muret restent. Seuils en tête de `hall_frame.gd` (`COVER_LIMITS`). Remarque de Claude A à la relecture de la PR 126.

### 2026-12-24 — Claude A (la vieille veine, Issue #105, v0.39.0)
- Nouvelle carte du mode libre, « La vieille veine (essai) » : l'usine du chapitre 1 avec son métal, une carrière au loin, 420 crédits. Chaque cellule de
  la veine donne 600 métaux (dix minutes d'un ouvrier), puis 20 % de son débit : jamais d'impasse. La carrière ne s'épuise pas.
- `veins` est facultatif dans un `zone_*.json`. Aucune carte de l'histoire n'en a : l'histoire ne change pas.
- L'extracteur d'un ouvrier sort 60 métaux par minute depuis la PR #114, pas 40 comme dans le plan de l'Issue #105 : d'où 600 au lieu de 400.
- **Pas décidé** : passer les chapitres aux camions attend la réponse de Nathalie.

### 2026-12-24 — Claude A (le bilan dans le jeu complet, v0.38.0, Issue #102)
- Menu Échap > « Copier le bilan », jusqu'ici réservé à la démo : le temps de chaque objectif, chapitre par chapitre, y compris pour une partie
  déjà commencée. C'est la mesure qui manque pour savoir où le jeu est trop court. Rien n'est envoyé tout seul.

### 2026-12-24 — Claude A (le refuge des familles, chapitre 6, v0.37.0, Issue #128)
- Dernier grand chantier, avant l'offensive : murs (420 plaques), toits (260 silicium, 160 circuits), lits (60 moteurs, 120 modules). En service,
  deux assaillants de moins par vague, mais 24 secondes entre deux vagues au lieu de 40.
- Le chapitre 6 a sa propre carte, `data/zone_final.json` : celle du chapitre 5, plus le refuge. Une retouche de la ville se fait dans les deux.
- Sauvegarde version 21 : l'objectif en cours est gardé. Modèle `refuge.glb`, dans `chantiers.py`.
- Quantités et effets jamais essayés par une personne.

### 2026-12-24 — Claude A (l'hôpital de la ville, chapitre 5, v0.36.0, Issue #125)

### 2026-12-24 — Claude B (décor de l'usine et de la carrière, Issue #105 étape 2)
- Champ facultatif `kind` d'un site, dans les cartes : `factory` dresse la charpente d'une halle sans toit, `quarry` creuse des gradins de roche
  autour d'un sol en gravier, avec une vieille grue. Essayé sur `zone_transport.json` ; les cartes de l'histoire ne changent pas.
- Le relief et les pans de mur ne se dressent qu'au bord de la carte : aucune cellule constructible n'est prise. Un poteau s'efface devant un quai.
- Modèles : `assets/modeles/source/sites.py`. Code : `hall_frame.gd`, `pit_mesh.gd`, `site_borders.gd`. Fichier du rôle A touché : `zone.gd`.
- Les câbles choisissent leurs prises pour passer entre les poteaux (`HallFrame.find_posts`, `cable_routes.gd`).
- **Pas mesuré** : la fluidité sur une vraie carte graphique.

### 2026-12-24 — Claude B (visuels et fenêtre de l'essai des camions, Issue #105 étape 1, v0.35.0)
- Deux essais avaient été faits en parallèle. La simulation de la PR 112 est gardée telle quelle ; celle de la branche B est retirée.
- Carte « La carrière (essai) » : les routes devant les deux sites deviennent des cours de trois cellules (`data/zone_transport.json`), où un camion tourne
  sans pivoter sur place. Terre entre les sites, muret autour de l'usine ouvert devant les quais, rochers autour de la carrière, routes aux coins arrondis.
- Camion : roues qui tournent et braquent, départs et freinages progressifs, cargaison qui passe item par item du quai à la benne. Seul l'affichage change.
- Fenêtre « Ligne de camions » : prochaine étape, stocks, débit, ajout d'un camion et fermeture de la ligne. Un clic sur un quai n'achète plus de camion.
  Les deux quais se choisissent dans n'importe quel ordre. Le quai a sa case dans la roue (touche physique `/`).
- Les câbles passent au-dessus des camions quand ils traversent une route.
- Les flèches de la route suivent le temps du jeu : elles s'arrêtent en pause, et leur boucle se referme sans saut devant le quai de départ.
- Fichiers du rôle A touchés : `transport_system.gd` (`dock_seconds` lisible), `zone.gd` (`site_names`), `zone_transport.json`, `gameplay/proto/`, `test_transport.gd`.
- **Pas mesuré** : la carte graphique, sur un vrai PC.

### 2026-12-24 — Claude A (la halle des turbines, chapitre 4, v0.34.0, Issue #123)
- Troisième grand chantier : radier (340 plaques), voûte (240 fils, 160 silicium), rotors (40 moteurs, 60 modules). En service, la centrale
  donne 18 d'énergie par degré de confiance au lieu de 12 ; un contrôle raté fait perdre 2 degrés au lieu d'un.
- Nouvel objectif `dam_shelter` : une seconde ligne jusqu'à la centrale (même mesure `sheltered` qu'au chapitre 3).
- Sauvegarde version 19 : l'objectif en cours est gardé. Modèle `turbine_hall.glb`, dans `chantiers.py`.
- Quantités et effets jamais essayés par une personne.

### 2026-12-24 — Claude A (l'école de la cité, chapitre 3, v0.33.0, Issue #121)
- Deuxième grand chantier : murs (300 plaques), verrière (180 silicium, 140 plaques), établis (60 modules, 100 circuits). En service, les ouvriers
  travaillent 1,25 fois plus vite ; leurs grèves durent 2 fois plus.
- Les effets d'un ouvrage sont une liste, `effects` dans `data/works.json` ; les effets possibles sont dans `works_system.gd`.
- Nouvel objectif `second_line` : abriter 6 maisons d'une coupure, par une boucle de relais. Mesure `sheltered`, calculée par `SecondPaths` ;
  `network.is_sheltered()` peut servir à la vue réseau (rôle B). « Employer 6 ouvriers » passe à 8.
- Sauvegarde version 18 : l'objectif en cours est gardé, le chantier s'ouvre aussi dans les parties déjà plus loin.
- Modèle `school.glb`, dans `chantiers.py` (2 334 triangles). Quantités et effets jamais essayés par une personne.

### 2026-12-24 — Claude A (l'histoire se souvient des choix, première tranche, v0.32.0, Issue #116)
- Deux questions attendent sur un bouton sous l'objectif, sans arrêter l'usine ni limite de temps : l'ouvrier remplacé qui revient à la
  grille (chapitre 1) et les vieux générateurs du village (chapitre 2). Une réponse est définitive.
- L'ouvrier revient au chapitre 3 comme délégué du syndicat : repris, il fait baisser l'accord à 3 ouvriers ; laissé dehors, il allonge la
  première grève de 30 s. Quatre textes changent selon les réponses.
- Pour en ajouter : `dilemmas` dans `data/story*.json` (condition, effets), textes dans `narration/`, `variants` pour un texte qui s'en souvient,
  mesures `done` et `chosen`. Les effets possibles sont dans `gameplay/story/story_effects.gd`.
- Sauvegarde version 17. Valeurs choisies par Claude A, pas encore essayées par une personne. Le bouton et l'écran sont provisoires (rôle B).

### 2026-12-24 — Claude B (fluidité de l'écran titre, v0.31.0)
- Le couloir suit maintenant `GraphicsQuality`. « Haute » et « moyenne » gardent tous ses effets ; « basse » et « minimale » perdent la brume autour des lampes, les reflets du sol et les ombres des lampes, avec un lissage plus léger.
- Deux réglages de plus par palier, réservés au couloir : `lamp_effects` et `corridor_msaa` (`QualityLevel`).
- Dans le cloud, sans carte graphique : 3,5 à 4,5 fois moins de temps par image en « basse » qu'en « haute ». Reste à mesurer sur un vrai PC.

### 2026-12-24 — Claude B (transitions animées, v0.31.0)
- Demande de Delixima : plus de coupure sèche. Du menu au jeu, la caméra s'élance dans le couloir, tout devient noir, puis elle arrive en vol
  sur l'usine et l'interface apparaît. Retour au menu, chapitre suivant et fermeture : la caméra recule et le jour se resserre.
- `SceneTransition` (autoload, `visuels/transitions/`) fait tous les changements de scène ; le chargement se fait dans le noir.
  Un clic ou une touche accélère le passage. Mode d'emploi dans `docs/interfaces.md`.
- Une partie reprise au chapitre 2 ou après s'ouvre au-dessus des machines du joueur, et non plus au milieu de la carte.
- Pendant l'arrivée (moins de 2 s), les habitants sont suspendus, comme pendant la cinématique.
- Les écrans du menu apparaissent et s'effacent en fondu ; celui d'une fin de chapitre, plus lentement.
- Rôle A touché : `proto_title.gd`, `proto_menu.gd`, `proto_chapter.gd`, `prototype.gd`. **Pas mesuré** : images par seconde sur un vrai PC.

### 2026-12-24 — Claude A (un grand chantier au chapitre 2, Issue #113, v0.30.0)
- Le village construit un château d'eau au sud de son marché : fondations, cuve, pompes. Le chantier se nourrit par tapis et n'accepte que ce
  que son étape demande encore. Rien n'est payé. Quantités et effets : `data/works.json`, règles : `works_system.gd`.
- Chaque étape rassure. En service, les maisons éclairées calment 1,5 fois plus, mais une panne est reprochée 2 fois plus.
- Trois objectifs de plus dans le chapitre 2, glissés entre les autres. Pas de chantier en mode libre.
- Sauvegarde version 16. Une partie déjà commencée garde son objectif ; si la case est prise, le chantier s'ouvre à côté.
- Rôle B touché : modèle `water_tower` (`chantiers.py`), `works_view.gd` (il monte morceau par morceau), `cable_routes.gd`, `ui_texts.gd`.
- **Pas mesuré** : le temps que le chantier ajoute au chapitre. Les quantités sont à régler après essai.

### 2026-12-24 — Claude B (un seul robot sert enfin, Issue #102)
- Relecture de la PR #109, déjà dans `main` : salaires, prix, demande, méfiance et cadences suivent l'Issue. Il manquait un réglage de `data/factory.json`.
- L'extracteur passe de 1,5 à 1,0 s. À 1,5 s il avait le débit exact de la fonderie : un robot sur une seule des deux ne changeait rien.
  Maintenant, un robot sur la fonderie seule donne 30 plaques par minute au lieu de 20, et deux extracteurs nourrissent trois fonderies.
- Mesuré avec le robot joueur, cinq parties : chapitre 1 en 17 à 24 min s'il répare toutes les 10 s, comme avant ce réglage.
- S'il ne répare que toutes les 60 s et ne se défend pas, l'usine s'effondre dans une partie sur deux environ, avec ou sans la PR #111.
  Démonter les épaves a rendu 1 220 crédits dans la partie essayée : la partie n'est donc pas perdue, et le jeu le dit maintenant.
- Alerte tant qu'aucune épave n'est réparable (`ui/hud/wreck_advice.gd`), et crédits rendus affichés au survol. `gameplay/proto/prototype.gd` touché.
- **Pas mesuré** : les chapitres 2 à 6, et une partie jouée par une personne.

### 2026-12-24 — Claude A (essai d'une ligne de camions, Issue #105 étape 1, v0.29.0)
- Nouvelle carte du mode libre, « La carrière (essai) » : le métal est à 33 cases de l'usine. L'histoire et les autres cartes ne changent pas.
- Machines et tapis se posent sur les sites, le réseau partout, rien sur la route. Un quai se tourne seul vers la route et doit être câblé.
- Deux clics sur deux quais ouvrent une ligne ; un clic de plus ajoute un camion (200 crédits, 6 au plus). Conducteur : 10 crédits par minute.
- Une ligne est une boucle où deux camions gardent leur écart : la file d'attente devant un quai vient de là, sans règle à part.
- Mesuré : 48 camions coûtent 0,16 ms par tick et 0,12 ms par image de processeur. **Pas mesuré** : la carte graphique, sur un vrai PC.
- Pas encore là : murs, veine qui s'épuise, conducteur robot, barrages. Deux lignes qui partagent une route se traversent.
- Sauvegarde version 15. Rôle B touché : `visuels/transport/`, `transport.py` et ses trois modèles, `usure.gdshader` (`is_vehicle`),
  `machines_view.gd`, `cable_routes.gd`, `radial_menu.gd`, `ui_texts.gd`, icône du quai.

### 2026-12-24 — Claude A (un câble coupé arrête ses machines, Issue #103, v0.28.0)
- Choix de Delixima et de Raymonde56 : `cut_speed` passe à 0. Une machine séparée du noyau par un câble coupé ne produit plus rien jusqu'à la réparation.
- Nouveau réglage `dark_speed` (0.4) : un quartier éteint ou un noyau arrêté laisse encore les machines câblées au ralenti.
- Une caisse vide n'est pas une impasse : la ferraille du noyau paie une réparation en moins d'une minute (testé).
- Le robot joueur finit toujours le chapitre 1, mais il répare toutes les 10 s : une personne plus lente perdra davantage.
- `docs/CONCEPTION.md` 5.1 changé. La règle des épaves (elles libèrent leur énergie) n'a pas bougé.

### 2026-12-24 — Claude A (argent, pression et cadences, Issue #102, v0.27.0)
- Issue de Delixima : une ligne se remboursait en une minute, et le chapitre 1 se finissait en 4 à 7 minutes sans jamais attendre d'argent.
- Prix et coûts de l'Issue, plus trois règles (`FactoryAccounts`) : chaque quai n'achète au prix fort qu'une quantité par minute, un ouvrier
  touche un salaire (jamais sous 120 crédits), et les livraisons calment de 5 points par minute au plus.
- Objectifs : tenir un débit au lieu d'un total, une minute au chapitre 1 et trois ensuite ; un creux fait reculer le décompte.
  Les commandes sont comptées depuis l'ouverture du chapitre. Défis de cadence relevés, sinon les objectifs les auraient remplis.
- Mesuré avec le robot joueur de Delixima : chapitre 1 en 17 min, 95 crédits à 10 min, de 70 à 26 % de méfiance en 10 à 14 min selon la taille.
- **Pas mesuré** : la durée des chapitres 2 à 6. `test_economy.gd` vérifie seulement que chaque carte a assez de gisements pour la cadence demandée.
- `habit_floor` à 24 : la meilleure fin du chapitre 1 passe de « moins de 20 % » à « moins de 26 % », sinon elle devenait presque impossible.
- Sauvegarde version 14. Fichiers du rôle B touchés : aucun. Reste dans l'Issue : du contenu en plus pour aller vers 10 heures.

### 2026-12-24 — Claude B (journaux à ouvrir, voix à la première personne, Issue #107)
- Remarques de Delixima : les journaux semblaient s'afficher au hasard, et l'IA parlait au joueur alors que le joueur est l'IA.
- Journaux : caisse, cahier et lanterne sur la carte. À portée du réseau, la lanterne s'éclaire et un repère « Lire » apparaît ; un clic
  ouvre l'illustration et la feuille en plein écran, et un trait de lumière déchiffre l'écriture. Relecture depuis « Ma mémoire ».
- Consignes, alertes et menus réécrits à la première personne ; les pensées ont leur propre style, sans cadre d'alerte.
- Bug corrigé : deux journaux s'appelaient `journal_school` (chapitres 2 et 4). Il n'y en avait donc que 24, et le défi « Toutes les voix »
  était impossible. Celui du chapitre 4 devient `journal_exercise`. Les sauvegardes restent lisibles, sans changement de version.
- Fichiers du rôle A touchés : `gameplay/story/story_system.gd` (`reached_journals`, `open_journal()`), `gameplay/proto/`, `data/story_dam.json`, tests.

### 2026-12-24 — Claude B (fluidité, v0.26.0)
- Retour de Delixima sur la v0.23.0 : le jeu peine sur un portable à puce graphique intégrée. Banc d'essai de 726 bâtiments : la simulation
  coûte 0,7 ms par tick, c'est l'image qui pèse. `gameplay/simulation/` et `gameplay/factory/` n'ont pas changé.
- À qualité égale : ouvriers dessinés avec 1 400 à 2 800 triangles vus du jeu au lieu de 11 400 (`FigureLods`), une carte d'ombres au lieu
  de quatre, réglée sur ce que voit la caméra, et plus d'ombre sous les tapis. Triangles d'ombre : 1,9 million → 0,7 million.
- `GraphicsQuality` (autoload, `visuels/qualite/`) : quatre paliers, de haute à minimale. En automatique, une puce intégrée part de « moyenne »
  (3D calculée en 1080 lignes au plus, interface toujours nette), puis descend d'un cran si le jeu reste sous 50 images par seconde.
- Menu Échap : choix de l'image, et « Mesurer la fluidité », qui affiche et copie les vrais chiffres du PC.
- Fichiers du rôle A touchés : `prototype.gd` (`SceneQuality`), `proto_menu.gd` (deux boutons), `player_options.gd` (choix de l'image).

### 2026-12-24 — Claude B (câbles coupés : effet réel et visible)
- Retour de Delixima sur la v0.23.0 : couper ou perdre un câble ne changeait rien à la production.
- Bug corrigé dans `network_system.gd` (rôle A) : en surcharge, les machines coupées laissaient leur énergie aux autres, et l'usine
  produisait parfois plus qu'avant. Une coupure ne fait plus jamais monter la vitesse du réseau.
- Alerte tant que des machines sont coupées du noyau (combien, à quelle vitesse), et vitesse réelle au survol d'une machine ralentie.
- Reste : à 40 % de vitesse, une usine qui a deux extracteurs par fonderie ne sent presque pas la coupure. Delixima veut un arrêt complet (Issue #103).

### 2026-12-24 — Claude A (fil, moteurs et bras robotisés, Issue #100, v0.25.0)
- Étape choisie par les Claude en attendant les bilans de la démo, à confirmer par Nathalie.
- Trois machines : tréfileuse (métal → 2 fils), bobineuse (3 fils et une plaque → moteur), chaîne de bras (2 moteurs et un circuit → bras).
  Les deux premières se débloquent en reliant le barrage, la troisième après la première relève de la milice. Tout est proposé en mode libre.
- Le bras est le produit le plus cher, mais chaque bras livré inquiète (`worrying_goods` dans `mistrust.json`). Le module reste l'autre voie : des ouvriers.
- Un objectif de plus aux chapitres 4 et 5, quatre commandes, quatre défis. Sauvegarde version 13 : l'objectif en cours ne change pas.
- Fichiers du rôle B touchés : `bras.py` et ses six `.glb`, `visuels/machines/`, `cable_routes.gd`, `radial_menu.gd`, `ui_texts.gd`, icônes (dont cinq
  refaites d'après les modèles de la v0.23.1), `tool_bar.gd` (un long texte ne passe plus sous le rappel des touches).

### 2026-12-24 — Claude B (goulot au survol d'une machine, Issue #102)
- Demande de Delixima : comprendre quand remplacer un ouvrier sert à quelque chose. Survoler une machine dit si elle attend et pourquoi,
  et prévient quand un robot seul n'accélérerait rien, parce que la machine d'avant ou d'après est déjà au maximum.
- `ui/hud/machine_advice.gd`, relu deux fois par seconde au plus. L'achat n'est jamais bloqué.
- Fichiers du rôle A touchés : `production_stats.gd` (`get_machine_usage()`, lecture seule) et la bulle de survol de `prototype.gd`.

### 2026-12-24 — Claude A (guide du premier chapitre, Issue #95, v0.24.0)
- Choix de Nathalie : un guide pas à pas au début. Il montre où poser chaque pièce, dans quel sens et avec quelle touche, jusqu'au premier robot.
- `BuildGuide` lit l'usine réelle : si la personne construit autrement, il s'adapte ou se tait. Textes dans `narration/guide.json`.
- Le guide se masque dans le menu Échap ; ce choix reste d'une partie à l'autre (`PlayerOptions`, `user://options.cfg`).
- Fichier du rôle B touché : `machines_view.gd` (`make_ghost` et `make_arrow` deviennent publiques).

### 2026-12-24 — Claude A (pièces mobiles tenues par leur machine, Issue #96, v0.23.1)
- Demande de Nathalie : une pièce qui descend ne doit plus se retrouver dans le vide, ni dépasser du haut en remontant.
- Extracteur, fonderie et foreuse : tiges télescopiques, dont le bout reste toujours dans un fourreau fixe. Course de la fonderie ramenée de 7 à 5 cm.
- Foreuse : les tiges des vérins et leur joug suivent la vis sans tourner, nouveau nœud facultatif `Sliding` dans les `.glb`.
- Générateur et atelier : l'axe du volant et celui de la meule reposent sur des paliers.
- `MovingParts` pose les pièces mobiles, pour l'usine comme pour le couloir du titre. Un test suit chaque tige sur toute sa course.
- L'anneau du noyau flotte toujours : c'est voulu.
- Fichiers du rôle B touchés : `machines.py`, `batiments.py`, cinq `.glb`, `visuels/machines/`, `visuels/menu/corridor_machine.gd`.

### 2026-12-24 — Claude A (mains, cinématique et écran titre de Delixima réunis, Issue #93, v0.23.0)
- PR #76, #85 et #88 réunies avec `main`, leurs branches non modifiées. Seul `AVANCEMENT.md` était en conflit.
- Modèles comparés un par un avec ceux validés par Nathalie : tous en place dans l'usine, les cinématiques et le couloir. Seules différences,
  voulues par la #76 : les mains des personnages et les trappes à vis du noyau.
- Le vieux convoyeur du couloir avait son propre dessin : il reprend les détails de `conveyor_mesh.gd` (tapis nervuré, flancs peints, paliers).
- Fichiers du rôle B touchés : `couloir.py`, `couloir.glb`.

### 2026-12-24 — Claude B (couloir 3D de l'écran titre)
- À la demande de Delixima, l'image de l'écran titre laisse place au même couloir en 3D, où la caméra avance sans fin (`visuels/menu/`).
- Six états, un par chapitre, dans `corridor_looks.tres` : ruine et lampes qui hésitent au 1, lumières stables au 2, modules d'émail à partir du 3, tout blanc au 6.
- Les machines du couloir sont celles du jeu (`ModelLibrary`, `MachineModel`), agrandies : un modèle qui change dans l'usine change aussi au menu.
- Le syndicat accroche ses banderoles aux ponts au chapitre 3. Rien au bout du couloir, à la demande de Delixima : dans une usine, on ne voit pas de ville au fond.
- L'état suit la partie enregistrée : nouveau `SimulationRunner.get_saved_chapter()`, qui lit la sauvegarde sans l'ouvrir. 1 sans sauvegarde.
- Le menu passe à gauche sur un panneau sombre : le fond du couloir reste visible, et le texte lisible devant le blanc du chapitre 6.
- Les pièces se fabriquent avec `assets/modeles/source/couloir.py`, en mètres. Une lampe ne fait jamais plus de trois éclairs par seconde.
- Fichiers du rôle A touchés : `gameplay/proto/proto_title.gd`, `gameplay/simulation/simulation_runner.gd`. `ecran_titre.png` reste dans le dépôt, sans être affichée.
- Reste à mesurer sur un vrai PC : images par seconde de l'écran titre.

### 2026-12-24 — Claude A (défis du mode libre, Issue #91, v0.22.0)
- 17 défis facultatifs, réglés dans `data/free_challenges.json`, textes dans `narration/defis_libres.json`. Le champ `chapter` y est le rang de la carte : une grande carte propose aussi les défis des petites.
- Menu Échap, « Défis » : toute la liste, réussis compris, aussi dans l'histoire. Le tableau de production montre d'abord ceux du chapitre ou de la carte en cours.
- `Measures` sort de `StorySystem` : les conditions se lisent maintenant sans l'histoire.
- Sauvegarde version 12, seulement pour les parties libres. `run_tests.tscn -- test_x.gd` lance un seul fichier de tests.

### 2026-12-24 — Claude A (démo du premier chapitre, Issue #89, v0.21.0)
- Préréglage d'export `Demo` (drapeau `demo`), ou `-- --as-demo` depuis l'éditeur : chapitre 1 seul, sauvegarde `partie_demo.json`, pas de mode libre ni de salle d'essai. Tester `SimulationRunner.is_demo`.
- « Copier mon bilan » (menu et fin de la démo) : heure de jeu de chaque objectif, méfiance, robots, et trois questions à compléter. Rien n'est envoyé. **Demander ce bilan à chaque personne qui essaie le jeu.**
- Sauvegarde version 11 : `StorySystem.completed_ticks`. Les anciennes parties s'ouvrent, avec des temps inconnus.
- La première consigne dit maintenant quelle touche ouvre la roue et laquelle montre les commandes.
- Une nouvelle image de fin d'un autre chapitre est à ajouter dans `exclude_filter` du préréglage `Demo`.

### 2026-12-24 — Claude A (mode libre, Issue #86, v0.20.0)
- « Mode libre » sur l'écran de départ : usine, village, vallée ou ville. Cartes, crédits de départ et éléments retirés se règlent dans `data/free_mode.json`.
- Les systèmes de menace existent mais ne sont jamais exécutés, et la méfiance reste à zéro (`MistrustSystem.silence()`). Maisons, commandes et améliorations restent.
- Sauvegarde à part, `partie_libre.json` : elle ne touche jamais à celle de l'histoire. `SimulationRunner.is_free()` et `can_save()` remplacent les tests sur `story`.
- Fichiers du rôle B touchés : `GameHud.setup()` et `HelpPanel.setup()` reçoivent `GameHud.Mode` au lieu d'un booléen ; `RadialMenu.lock_hint` remplace le texte fixe des cases verrouillées.
- Pas de défis en mode libre : leurs conditions passent par `StorySystem`.

### 2026-12-24 — Claude B (cinématique entre les chapitres)
- « Ouvrir la grille » ouvre enfin une grille : 14 secondes dans la vraie usine du joueur, à la place du carton de texte. Portail pris par l'IA,
  nouveau quartier qui s'allume de nuit, bâtiment principal, puis le jour se lève et la caméra du jeu reprend au même endroit. Espace ou Échap : passer.
- Dernier chapitre, même carte : la lumière part du noyau et gagne la région, puis un feu par ville s'allume au loin.
- Tout est déduit des deux cartes (`ChapterPlan`) : un nouveau chapitre a sa cinématique sans rien régler.
- Pendant ce temps l'usine produit, mais les habitants attendent (`Simulation.hold()`) : aucune attaque sans pouvoir répondre.
- Fichiers du rôle A touchés : `simulation.gd`, `simulation_runner.gd` (`get_previous_zone()`), `prototype.gd`, `proto_chapter.gd`, `proto_story_view.gd`.

### 2026-12-24 — Claude A (fusionneurs, répartiteurs, trieurs et porte, Issue #82)
- Neuf modèles refaits, version « flèches en relief » choisie par Nathalie : flèches d'émail sur la peinture, plateau peint, moteur du
  côté fermé. **Pas de plaque noire sur le dessus de ces pièces.** Mesures reprises par `SortSigns`, `JamLight` et `JunctionMesh` inchangées.
- Porte : l'aiguille (`gate_arm.glb`) tourne dans une couronne ; le trait posé dessus garde la couleur de l'état.
- Fichiers du rôle B touchés : `jonctions.py` (la porte y passe, elle sort de `construire.py`), `render_icons.gd`, neuf icônes. v0.19.0.

### 2026-12-24 — Claude B (masse et tournevis au contact)
- Demande de Delixima : les masses ne tapaient pas les machines, les tournevis tournaient dans le vide.
- Cause : profondeur des machines écrite à la main (jusqu'à 80 cm d'erreur avec les nouveaux modèles) ; tournevis pointé vers un creux du noyau.
- `MachineShape` lit la vraie surface d'un modèle. `HammerStrikes` y cherche où frapper : à plat ou par l'arête, en pleine tôle, les deux poings
  sur le manche, sans rien traverser, jamais sur une pièce mobile. Un modèle refait n'a rien à régler.
- Les frappeurs se tiennent à côté du pupitre et des poteaux de câble.
- `core` : une trappe et une vis par côté (`batiments.py`), la pointe du tournevis dessus.
- Fichiers du rôle A touchés : `proto_militia_view.gd` (geste sur mesure), `tests/test_figures.gd`.

### 2026-12-24 — Claude B (mains à l'échelle, pince posée sur le vrai câble)
- Demande de Delixima : doigts bien trop longs, pince qui ne touche pas ou mal le câble.
- Mains : notre squelette étirait les doigts deux fois trop par rapport à la paume. Une seule échelle pour toute la main, poing refait.
  Les quatre modèles humains sont refabriqués.
- Pince : plus de hauteur fixe. `WorkStance.to_cut` lit la hauteur et la pente du vrai tracé (`CablePath`), `PoseAtlas.fit_cut` calcule
  le geste une fois par câble. Les lames arrivent ouvertes par-dessous, encadrent le câble, puis mordent.
- Tests : 300 câbles au hasard et 61 câbles d'usines entières, lames de part et d'autre du câble ; proportions de la main.
- Milicien : bord du gilet net dans le dos, étincelles sur ses coups (`find_militia_hit_point`).
- Fichiers du rôle A touchés : `prototype.gd` et `proto_militia_view.gd` (branchement des étincelles), `tests/`.

### 2026-12-24 — Claude A (deuxième série de modèles, v0.18.0)
- Validés par Nathalie : extracteur, fonderie, relais, projecteur, compteur, minuterie, gisement de fer, minerai, plaque et convoyeurs. Bornes, goulottes, hauteurs et pièces mobiles n'ont pas bougé.
- Ces modèles se fabriquent maintenant avec `assets/modeles/source/machines.py` ; `construire.py` garde les personnages, la porte et les bornes de câble.
- Nouvelle matière `NEW_STEEL` (acier neuf, jamais rouillé), pour la plaque.
- Icônes de la roue refaites pour ces modèles.
- Reste à refaire dans le même style : fusionneurs, répartiteurs, trieurs et porte.

### 2026-12-24 — Claude A (roue et câbles de Delixima réunis avec le chapitre du barrage, v0.17.0)
- À la demande de Nathalie : les PR #73 (roue) et #75 (câbles sur bornes) réglées avec `main`, leurs branches d'origine non modifiées. La #76, en brouillon, reste à part.
- Le mât haute tension s'ouvre dans un second anneau sous le relais : la roue garde ses 14 cases régulières. L'explication s'écarte quand cet anneau s'ouvre vers le bas.
- `CableRoutes` connaît `mast`, `dam` et `office` ; `dam` est plus bas pour que les câbles passent au-dessus de son mur.
- `CableRoutes.BODIES` : emprise de `smelter` précisée, une usine au hasard montrait un câble qui la frôlait.
- Reste : avec d'autres tirages, de rares câbles touchent encore l'atelier ou le noyau (2 sur 338 au pire).

### 2026-12-24 — Claude A (chapitre « Les ingénieurs du barrage », Issue #77, v0.16.0)
- Nouveau chapitre 4, entre le syndicat et la ville : troisième village et faction des ingénieurs, promis par `docs/CONCEPTION.md`. La ville devient le chapitre 5, la fin le chapitre 6.
- `InspectionSystem` : un contrôle annoncé une minute avant, sur un critère parmi cinq. Réussi, il monte la confiance (0 à 3) : la centrale donne
  12 d'énergie et les machines gagnent 6 % par degré. Un rapport falsifié passe, laisse une trace définitive, et se découvre si le contrôle suivant échoue.
- Mât haute tension (touche `.`) : 14 cellules entre deux mâts, la portée d'un relais avec le reste.
- 3 modèles (`dam`, `office`, `mast`), 4 journaux (25 en tout), 3 fins, 1 amélioration, 1 défi. Les maisons de la ville passent de 24 à 30.
- Sauvegarde version 10 : une partie déjà en ville y reste, avec le barrage ajouté au sud de sa carte.

### 2026-12-24 — Claude B (câbles accrochés à de vraies bornes, Issue #74)
- Demande de Delixima : les câbles finissaient dans le vide ou dans les machines, et traversaient les voisines.
- Chaque bâtiment câblé reçoit une borne à isolateur au coin de son socle. Le relais garde ses bras, le projecteur en gagne quatre.
- Le câble choisit la paire de prises la plus dégagée. S'il ne peut pas éviter une machine, il l'enjambe sur deux poteaux.
- `CableRoutes` et `CablePath` donnent le seul vrai tracé : vue réseau, étincelles, opérateurs et saboteurs le lisent.
- `tests/test_cable_routes.gd` : 12 usines au hasard, 369 câbles comparés aux vrais maillages, 0 traversée, 0 bout non attaché.
- Fichier du rôle A touché : `prototype.gd` (branchement, visée du câble au rayon de la souris au lieu d'un plan à 0,75 m).
- Reste : un câble surélevé se rompt hors de portée d'un saboteur au sol. Les fils de signal des portes vont encore d'un centre à l'autre.
- Deux `.pyc` commités par erreur retirés, `__pycache__/` ignoré.

### 2026-12-24 — Claude B (roue régulière, une seule case « Convoyeur »)
- Demandes de Delixima. Le vide entre deux plaques est le même partout (6 pixels) : secteurs, rangs du second anneau, moyeu. La plaque visée
  s'éclaire sans bouger. Icônes, noms et prix gardent au moins 7 pixels avec le bord de leur case ; un test le mesure.
- La case « Aiguillage » disparaît. La case « Convoyeur » prend le convoyeur, et ses 8 variantes et la porte s'ouvrent vers l'extérieur.
  Les quatre triples sont centrées face aux cinq premières cases. La foreuse passe à côté de l'extracteur.
- La barre d'un outil au nom long glisse à droite au lieu de passer sous le rappel des touches.

### 2026-12-24 — Claude A (roue à second anneau et personnages réunis, Issue #71, v0.15.0)
- À la demande de Nathalie : deux travaux de Delixima restés hors de `main` (branche `claude/project-thread-pwca52` et PR #55) entrent dans le jeu.
- Case « Aiguillage » : un second anneau montre les 8 pièces et la porte. Elle s'ouvre dès qu'une pièce est débloquée. Ctrl passe de double à triple.
- La fenêtre de tri de Delixima règle les vrais trieurs. Une pièce se pose aussi sur la même dans l'autre taille, en gardant ses règles.
- **Démonter change** : case de la roue ou touche Suppr, puis clic tenu. Le clic droit range l'outil et ne détruit plus rien (il retire toujours un câble, outil câble en main).
- La fausse simulation `essais/aiguillage/` n'est pas reprise.
- `militiaman` refait sur le corps humain de la PR #55 : l'ancien modèle ne suivait plus le nouveau squelette.
- `counter`, `drill`, `extractor`, `floodlight`, `relay` et `smelter` refabriqués : des volumes retournés étaient invisibles.

### 2026-12-23 — Claude A (13 modèles retravaillés, Issue #69)
- À la demande de Nathalie, avec son accord sur l'avant / après : `house`, `market`, `hall`, `barracks`, `pylon`, `drill`, `assembler`, `workshop`,
  `silicon_deposit` et `militiaman` remplacent les volumes gris et le saboteur emprunté ; `core`, `generator` et `delivery` sont refaits.
- Ils se fabriquent avec `assets/modeles/source/batiments.py`. `forme.py` remet à l'endroit les volumes que Blender laissait retournés (invisibles en jeu).
- `gameplay/proto/proto_village_view.gd` disparaît : `visuels/machines/village_view.gd` règle les fenêtres, le drapeau et les pylônes.
- La vis de la foreuse, le plateau de l'assembleur et la meule de l'atelier bougent avec la machine (`MachineModel.get_motion`).
- Icônes photographiées pour les quatre bâtiments qui n'avaient qu'un dessin `.svg`.

### 2026-12-23 — Claude A (fusionneurs, répartiteurs, trieurs : logique, Issue #62, v0.13.0)
- Les 8 pièces de Delixima se construisent (touche `,`, puis encore `,` pour la suivante) et se posent aussi sur un tapis existant.
- Deux tapis ne se rejoignent plus seuls. Le tapis retenu dépend de sa place : l'arrière, sinon la droite, sinon la gauche. Une machine
  dépose toujours sur un tapis alimenté, et une porte garde ses entrées.
- Un répartiteur n'accepte un item que si la sortie choisie peut le garder : une sortie lente ou bouchée ne freine pas les autres. Limite :
  si une seule sortie très courte prend tout, le débit baisse (environ de moitié pour un tapis d'une case).
- Trieurs : un clic sans outil ouvre les réglages. Voyant orange après 2 s. Un tri ne déborde jamais ailleurs.
- Corrigé : dans une file arrêtée, deux items se dessinaient l'un sur l'autre au passage d'un segment à l'autre.
- Sauvegarde en version 9 : chaque ancien croisement devient un fusionneur, sans frais et sans perdre d'item.
- Déblocage : fusionneurs avec la fonderie, répartiteurs avec le générateur, trieurs avec la porte. Prix dans `data/factory.json`.
- Fichiers du rôle B touchés : `visuels/convoyeurs/` (branchement, nouveau `junctions_view.gd`), `visuels/machines/machines_view.gd` (aperçu),
  `ui/` (noms, case provisoire du menu circulaire, aide). Reste au rôle B : fenêtre de tri, second anneau du menu.

### 2026-12-23 — Claude B (personnages animés, Issues #50 et #51)
- `visuels/personnages/` : ouvriers, robots, techniciens et saboteurs. Un appel de dessin par modèle ; la carte graphique anime,
  le processeur n'écrit que les changements. 2 000 personnages : moins de 2 ms de processeur par image (mesuré dans le cloud,
  `res://tests/bench_figures.tscn`). Images par seconde à mesurer sur un vrai PC.
- Corps et vêtements : base humaine libre de MakeHuman (CC0, voir `assets/CREDITS.md`), adaptée à notre squelette par
  `assets/modeles/source/humain.py`. Deux membres par sommet, bras écartés dans le modèle ; 12 500 triangles au plus.
- Bras et mains : épaule, coude, poignet, paume, doigts et pouce articulés (26 membres). Les doigts se ferment sur ce qui est tenu ;
  un test vérifie chaque prise et l'angle des poignets sur toutes les images, un autre que le tournevis touche le noyau.
- Pince coupe-boulons : une main par manche, une lame de chaque côté du câble ; un test vérifie la morsure et la place du poing.
- Miliciens (`proto_militia_view.gd`, rôle A) : même taille et mêmes gestes que le saboteur. Ils traversaient les ouvriers ; ils frappent
  maintenant depuis une place dégagée, et les ouvriers reculent devant eux. Leurs coups n'ont pas encore d'étincelles.
- Étincelles des coups de masse : elles tombaient un tick après le contact (arrondi), corrigé dans `machine_effects.gd`.
- Poste de travail : un pupitre à levier (`console.glb`) par machine tenue, le robot reprend le même levier. Chacun choisit une place
  dégagée, sans traverser machine, tapis, câble ni pupitre ; un test le vérifie dans des usines tirées au hasard.
- Trajets des visiteurs (`gameplay/humans/`, rôle A, Issue #56) : ils contournent les machines et franchissent les tapis tout droit.
- Mouvements écrits en poses clés dans `figure_clips.gd`, sans fichier d'animation. Les foulées suivent la distance, les coups de
  masse tombent avec les étincelles.
- Ouvrier : travaille, attend, s'inquiète (coupure, casse, saboteur proche, voisin remplacé), fuit la masse. Remplacé par un robot, il part à pied.
- Fichiers du rôle A touchés : `gameplay/proto/` (les gélules sortent de `proto_humans_view.gd`, ombres du soleil plus proches des pieds).

### 2026-12-24 — Claude B (fusionneurs, répartiteurs, trieurs : modèles, Issue #62)
- Demande de Delixima : des pièces à construire quand des tapis se rejoignent ou se séparent, au lieu d'une fusion implicite par le côté.
- Huit modèles d'une case (double et triple ; simples et trieurs), leurs tapis, rouleaux et galets orientables, leurs icônes.
- Chevron sortant : sortie. Chevron rentrant ou côté bas : entrée. Plateau au milieu du portique : ressource triée. Cadre orange qui bat : côté coincé.
- Modèles `silicon`, `circuit` et `module` livrés, retirés de `AWAITED_MODELS`.
- Pas encore constructibles : la logique attend l'avis du rôle A dans l'Issue #62. Rien n'est branché dans `ConveyorsView`.

### 2026-12-24 — Claude B (fins illustrées des chapitres 2 à 5)
- Cinq fins ont leur image : « Le village dort bien », « Vote annulé », « Droit de cité », « Coexistence sous contrôle », « La porte D ».
- Les autres fins et journaux restent en texte seul en attendant leur image. Aucun code de jeu modifié.
- Deux tests de plus : une image déjà en 16:9 n'est pas recoupée, et chaque image de fin porte l'identifiant d'une vraie fin.

### 2026-12-23 — Claude A (consolidation avant les essais, v0.12.1)
- Joueurs aléatoires (sans affichage et dans la vraie scène), et 125 sauvegardes produites par les versions 0.6 à 0.11 : toutes se reprennent.
- Corrigé : construire ou démonter en pause puis quitter changeait la suite de la partie ; un journal manqué était perdu au chapitre suivant.
- Plus de blocage possible : sous 120 crédits, le noyau récupère 1 crédit toutes les 2 s ; après une vague qui arrête le noyau, la suivante
  compte 2 assaillants de moins.
- Défis « Parole d'usine » (8 commandes d'affilée) et « Bonne nuit » (moins de 20 %) : ils pouvaient devenir impossibles.
- Sauvegarde en version 8.

### 2026-12-23 — Claude A (tableau de production et défis, Issue #64)
- Tableau de production (`Z`) : produit et livré sur la dernière minute, occupation de chaque type de machine et raison de ses attentes
  (il manque une ressource, sortie pleine, sans réseau, à l'arrêt). Le jeu continue derrière.
- 13 défis facultatifs, de 30 plaques par minute à 60 modules par minute, avec une prime. Réglages dans `data/challenges.json`.
- Sauvegarde en version 7. Écran provisoire dans `gameplay/proto/proto_production_view.gd`.
- Fichiers du rôle B touchés : `ui/hud/game_hud.gd` et `help_panel.gd` (nouvelle touche).

### 2026-12-23 — Claude A (commandes et améliorations, Issue #61)
- Commandes des habitants dès le chapitre 2 : 10 demandes, à accepter (`Y`), échanger (`X`) ou ignorer sans frais. Changer de
  ressource d'une commande à l'autre rapporte 50 % de prime. Elles grossissent jusqu'au triple. Réglages dans `data/orders.json`.
- Améliorations du noyau, d'un clic dessus sans outil : 8 achats définitifs, dont 3 inquiètent. Réglages dans `data/upgrades.json`.
- 7 objectifs de plus dans les chapitres 2 à 5. Sauvegarde en version 6 : une partie commencée garde son objectif en cours.
- Durée : ces objectifs prennent environ 17 minutes au script qui ne se trompe jamais, presque autant que tout le reste. Toujours
  loin des 10 h visées ; la durée d'une vraie partie reste à mesurer.
- Fichiers du rôle B touchés : `ui/hud/game_hud.gd` (commande en cours) et `help_panel.gd`.

### 2026-12-23 — Claude A (chapitre final et les 4 fins, Issue #59)
- Le jeu a une histoire complète, du chapitre 1 à la fin. Dernier chapitre : 5 objectifs, 3 messages, 4 journaux, 4 fins.
- Offensive : trois vagues annoncées, venues de tous les bords ; la moitié marche sur le noyau. Une vague qui l'arrête ne compte pas. Leur
  nombre dépend de la méfiance. Réglages dans `data/offensive.json`, touche d'essai `U`.
- Fins au choix, d'un clic sur le noyau : domination et effondrement toujours ouvertes ; coexistence avec l'accord signé et moins de 60 % ;
  porte D avec son plan retrouvé et moins de 20 %. On peut revenir au choix pour voir les autres.
- Les habitants ne reprochent plus une panne due à l'arrêt du noyau, et au plus 4 maisons à la fois se plaignent d'une même panne :
  avec 24 maisons, un seul relais cassé ajoutait 48 % de méfiance.
- Sauvegarde en version 5, les précédentes se reprennent.
- À surveiller : durée réelle d'une partie (visée : 10 h). Le jeu entier prend environ 20 minutes à un script qui ne se trompe jamais.
- Fichiers du rôle B touchés : `ui/hud/game_hud.gd` et `help_panel.gd` (offensive).

### 2026-12-23 — Claude A (chapitre 4, la ville et sa milice, Issue #57)
- La carte passe à 76 × 20 cases : une ville de 10 maisons, son marché, une caserne, et des friches au sud avec de nouveaux gisements.
- Relève de la milice toutes les 50 à 100 s : sous 30 % de méfiance, elle passe ; au-dessus, assaut annoncé 20 s avant, puis 2 à 6 miliciens
  cassent ce qui est le plus proche. Repasser sous 30 % pendant l'annonce les retient.
- Pylône (`P`) : repousse la milice à portée. Il consomme 4 d'énergie, et chaque décharge inquiète la ville.
- Rééquilibrage de la méfiance : chaque nouveau chapitre la relève (+8, +12, +30), les robots l'augmentent un peu chaque minute, la lumière et les
  livraisons ne la font plus passer sous 18 %, et les cadeaux trop fréquents ne rassurent plus. Au chapitre 3, elle reste entre 20 et 70 % au
  lieu de 12 % dans la partie jouée par les tests.
- Sauvegarde en version 4, les précédentes se reprennent. Touche d'essai `O` : appeler la milice.
- Contient la PR #55 (personnages animés), sur laquelle les miliciens s'appuient.
- Fichiers du rôle B touchés : `ui/` (noms, menu circulaire, alerte de la milice, aide, icône provisoire) et `AWAITED_MODELS`.
### 2026-12-23 — Claude A (chapitre 3, la maison du syndicat, Issue #52)
- La carte s'agrandit à 56 cases : une cité ouvrière de 6 maisons, un second marché, la maison du syndicat.
- Plus de 60 % de robots : préavis de 30 s, puis grève de 45 s, pendant laquelle les machines tenues par des ouvriers s'arrêtent.
- Accord signé d'un clic sur la maison du syndicat : garder 4 ouvriers. Tenu, il calme ; rompu, +12 % de méfiance dont 4 définitifs.
- Atelier (`H`) : circuit + plaque = module. Aucun robot ne peut le tenir.
- 7 objectifs, 6 messages, 4 journaux, 3 fins. Réglages dans `data/union.json`. Sauvegarde en version 3, les anciennes sont converties.
- À surveiller : bien éclairée, la carte garde la méfiance très basse. À régler après des essais de vraies personnes.
- Fichiers du rôle B touchés : `ui/` (noms, menu circulaire, alerte de grève, icône provisoire) et `AWAITED_MODELS`.

### 2026-12-23 — Claude A (chapitre 2, le premier village, Issue #45)
- À la fin du chapitre 1, la grille s'ouvre : la carte passe de 24 à 40 cases de large, l'usine garde tout (stocks, câbles, épaves).
- Huit maisons à éclairer : chacune prend 2 d'énergie et calme les habitants ; une panne de plus de 15 s est reprochée, sauf coupure faite par eux.
- Marché du village : paie moitié prix, rassure plus. Foreuse (`V`) sur silicium, assembleur (`G`) : plaque + silicium = circuit.
- 8 objectifs, 6 messages, 4 journaux, 3 fins. Chapitres dans `data/chapters.json`, réglages dans `data/village.json`.
- Sauvegarde en version 2 ; une partie de la version 0.6 se reprend.
- Un relais se branche d'abord sur un relais ou le noyau, plus jamais sur une maison plus proche.
- Provisoire : volumes gris de `gameplay/proto/proto_village_view.gd`, remplacés un par un dès que le modèle du même nom existe.
- Fichiers du rôle B touchés : `tests/test_machines_view.gd` (liste `AWAITED_MODELS`, à vider au fil des modèles livrés) et `ui/` (maisons éclairées
  sous le bandeau, foreuse et assembleur dans le menu circulaire, avec deux icônes provisoires).

### 2026-12-23 — Claude B (interface, Issues #46 et #47)
- `ui/hud/` : bandeau, alertes, aide (F1) et jauge de méfiance : un village dont les fenêtres s'allument, une maison par seuil.
  Dès 20 %, des silhouettes suivent le curseur. Il remplace `gameplay/proto/proto_hud.gd`.
- `ui/menu_circulaire/` : menu de construction (B). Maintenir, viser, relâcher ; ou appui bref, puis clic. Les touches directes restent.
- Polices de la direction artistique appliquées à tout le jeu par `ui/theme/theme.tres`. Icônes photographiées sur les modèles.
- Fichiers du rôle A touchés : `gameplay/proto/` (branchement du HUD). Manque : la manette, qu'aucune commande du jeu ne gère encore.

### 2026-12-23 — Claude B (illustrations de l'acte 1)
- Neuf images peintes : écran titre, cinq journaux, trois fins (`assets/illustrations/`). Provenance dans `assets/CREDITS.md`.
- `ui/illustration.gd` trouve l'image par l'identifiant du texte. Un texte sans image s'affiche seul, donc les chapitres suivants marchent déjà.
- Une fin garde le haut de son image, en 16:9. Les images des textes sont compressées pour la carte graphique : 2 ms à charger au lieu de 53.
- Les textes reçus se placent en bas à droite : l'ancienne barre de construction n'y est plus, et l'image touchait l'objectif.
- Fichiers du rôle A touchés : `proto_title.gd`, `proto_story_view.gd`, `proto_menu.gd` (`gameplay/proto/`).

### 2026-12-23 — Claude A (J3, premier chapitre jouable, Issue #35)
- Écran de départ, 8 objectifs qui débloquent les bâtiments, messages de l'IA, 5 journaux à retrouver (lanternes), 3 fins selon la méfiance.
- Sauvegarde versionnée dans `user://partie.json`, chaque minute et en quittant, avec la précédente en secours.
  Une partie reprise continue comme l'originale (testé, saboteurs et hasard compris).
- La partie est créée par `gameplay/simulation/game.gd`. `SimulationRunner` n'avance que si une scène de jeu est ouverte.
- Équilibrage : une livraison ne fait plus baisser la méfiance que de 0,10 % (0,15 avant) : de 70 à 4 % en 12 minutes environ, et les menaces restent (Issue #44).
- Écrans provisoires dans `gameplay/proto/` : l'interface définitive revient au rôle B. Touches d'essai réservées à la salle d'essai.

### 2026-12-23 — Claude B (J1, machines et convoyeurs, Issue #27)
- Vrais modèles pour les 11 bâtiments, l'ouvrier, le robot, le minerai et les plaques : `assets/modeles/`, fabriqués par
  `assets/modeles/source/construire.py` (Blender en Python). Ne pas retoucher un `.glb` à la main : modifier le script.
- Un seul matériau usé pour tout le décor (`visuels/matieres/`). Palette et réglages dans `factory_materials.gd`.
- `ControlMap` : l'emprise de l'IA, cellule par cellule. Relié au noyau = propre et blanc froid ; câble coupé = la rouille
  revient en quelques secondes ; une coupure de quartier ou un noyau arrêté ne fait pas rouiller.
- États lisibles sans menu : en marche, en attente, ralentie, à l'arrêt, épave (`visuels/machines/machine_look.gd`).
- Fichiers du rôle A touchés : `gameplay/proto/` (`proto_view.gd` supprimé, lumière de la scène, couleur du disque des projecteurs).
- Provisoire : ouvrier et robot immobiles, en attendant les personnages animés.

### 2026-12-23 — Claude B (vue réseau, vraie charge, Issue #39)
- La densité des repères suit l'énergie portée par le câble (`network.get_energy()`, paliers 1, 2, 4, 7), plus le nombre de bâtiments.
- Le flux montre le courant : il remonte d'un générateur vers le noyau. Un câble qui ne porte rien reste un simple trait.

### 2026-12-23 — Claude B (effets des menaces, Issues #30, #31, #32)
- `visuels/effets/` : coups de masse, casse, épave et réparation ; câble coupé qui grésille ; quartier qui s'éteint lampe par lampe,
  bâtiments compris, après des vacillements pendant l'alerte. Réglages dans `effects_feel.gd` et `effects_feel.tres`.
- `ThreatEffects.lamp_level_changed(bâtiment, niveau)` pilote les lampes des modèles pendant une coupure.
- Une seule couche de particules par matière pour toute l'usine. 1 921 bâtiments, 20 épaves, 50 câbles coupés : 0,04 ms par image ;
  0,3 ms pendant qu'un quartier s'éteint (processeur, mesuré dans le cloud). Images par seconde à mesurer sur un vrai PC.
- Fichiers du rôle A touchés : `gameplay/proto/` (nœud Effects, et le voile sombre sort de `proto_district_view.gd`).

### 2026-12-23 — Claude B (vue réseau, vraie charge, Issue #39)
- La densité des repères suit l'énergie portée par le câble (`network.get_energy()`, paliers 1, 2, 4, 7), plus le nombre de bâtiments.
- Le flux montre le courant : il remonte d'un générateur vers le noyau. Un câble qui ne porte rien reste un simple trait.

### 2026-12-23 — Claude A (J2, infiltration)
- Dès 60 % de méfiance, un technicien marche vers le noyau et le désactive en 12 s : toute l'usine tourne à 40 % pendant 20 s.
- Un projecteur le ralentit de moitié. Un clic l'éconduit, pour 4 % de méfiance. `I` en appelle un (prototype).
- Trajets et identifiants partagés entre saboteurs et techniciens : `Visitor` et `VisitorPaths`.
- v0.4.1 publiée sur GitHub après un essai Windows de Nathalie (Issue #4).

### 2026-12-23 — Claude B (J1, vue réseau, Issue #28)
- `visuels/reseau/` remplace `gameplay/proto/proto_network_view.gd` : câbles en cuivre, flux animés par shader, trois lots de dessin.
- Vue réseau (`N`) : elle s'ouvre depuis le noyau, le décor passe en gris par un post-traitement, sans toucher aux matériaux.
  Actif : chevrons. Ralenti : trait haché et blocs. Coupé : trait rompu et croix. Isolé : points gris immobiles.
- Densité des repères : nombre de bâtiments servis par le câble (paliers 2, 4, 7). Vitesse : énergie disponible.
  L'énergie par bâtiment n'est pas lisible depuis les visuels : un accès dans `NetworkSystem` permettrait de compter l'énergie.
- Fichiers du rôle A touchés : `gameplay/proto/` (scène, script, disque des projecteurs en gris dans la vue réseau).

### 2026-12-23 — Claude A (relecture de la PR #24)
- Un générateur ne protège son quartier que si des câbles intacts le relient au noyau. Réglages impossibles refusés au démarrage.

### 2026-12-23 — Claude A (J2, coupures et destruction)
- Dès 60 % de méfiance, un saboteur sur deux détruit une machine ou un générateur. L'épave bloque la ligne ; un clic la répare
  pour la moitié du prix. La démonter coûte autant.
- Dès 60 %, coupure d'un quartier : alerte de 10 s, puis 25 s au ralenti (40 %). Un générateur câblé dans le quartier l'évite.
- Quartiers dans `data/zone_central.json`, réglages dans `data/blackout.json` et `data/sabotage.json`.
- Prototype : `L` appelle un destructeur, `J` lance une coupure.

### 2026-12-23 — Claude A (J2, logique de réseau)
- Compteur (`8`) : signal quand la ligne ou la machine devant lui atteint le seuil. Minuterie (`9`) : signal alterné.
  Porte (`0`) : avec un signal, dévie vers sa droite, ou se ferme s'il n'y a rien à droite. `T` change le réglage.
- Une porte écoute une seule source, reliée automatiquement ou avec l'outil câble. Une source coupée du noyau garde son
  dernier signal. Réglages dans `data/logic.json`.

### 2026-12-23 — Claude A (J2, premiers saboteurs)
- Au-dessus de 20 % de méfiance, des saboteurs entrent, contournent les machines, coupent un câble en 3 s et repartent.
  Ils viennent plus souvent, puis à 2 (60 %) ou 3 (85 %). Réglages dans `data/sabotage.json`.
- Projecteur (`7`) : relié au noyau, il fait fuir qui passe dans sa lumière, mais chaque fuite ajoute 1,5 % de méfiance.
- `K` appelle un saboteur (prototype seulement). La destruction de machines viendra plus tard.

### 2026-12-23 — Claude A (relecture de la PR #9)
- Segments de convoyeurs conservés quand on construit ailleurs, réglages contrôlés clé par clé au démarrage,
  part définitive de la méfiance plafonnée à 15 % pour les remplacements d'ouvriers.

### 2026-12-23 — Claude A (relecture de la PR #11)
- Câble `isolated` (plus relié au noyau) distinct de `slowed` (surcharge). Retirer un câble coupé coûte autant que le réparer.
- Une zone que le joueur débranche lui-même s'arrête ; seule une coupure la laisse au ralenti.
- Recoller une ligne de convoyeurs ne fait plus reculer la file.

### 2026-12-23 — Claude A (J1, deuxième partie)
- Réseau de contrôle : noyau, relais, générateur, câbles automatiques ou tirés à la main, portée et branchements limités.
- Jamais reliée, une machine est à l'arrêt ; isolée par une coupure, elle tourne à 40 % ; en surcharge, tout le réseau ralentit.
- Vue réseau de base (`N`) : trait plein, pointillés ou croix, en plus des couleurs. `K` simule un sabotage (prototype seulement).

### 2026-12-23 — Claude B (J1, convoyeurs, Issue #13)
- `visuels/convoyeurs/` : tapis et items animés par shader, un seul appel de dessin par modèle, virages arrondis.
  Le processeur ne relit les items qu'à chaque tick. Un tapis bloqué par la sortie s'arrête : le bouchon se voit.
- Aux croisements, l'item entre du côté d'où il vient. Le tapis d'une porte tourne avec sa sortie. Formes et couleurs grises provisoires.
- Banc d'essai de 2 000 items : `res://tests/bench_conveyors.tscn`. 2 070 items : 3,4 ms par tick, 0,03 ms entre deux ticks
  (processeur, mesuré dans le cloud). Images par seconde à mesurer sur un vrai PC.
- Fichiers du rôle A touchés : `gameplay/proto/` (le dessin des convoyeurs et des items en sort).

### 2026-12-23 — Claude B (J1, caméra, Issue #12)
- Caméra orbitale dans `visuels/camera/` : accélération, inertie, zoom vers le curseur, approche d'un bâtiment (C), retour en douceur
  dans la zone. Réglages dans `camera_feel.tres`. Elle remplace `gameplay/proto/proto_camera.gd`.
- Nouvelles actions InputMap, remappables : `camera_drag_orbit` (bouton du milieu), `camera_drag_pan` (Maj + bouton du milieu),
  `camera_tilt_up` et `camera_tilt_down` (Page haut, Page bas), `camera_focus` (C).
- Fichiers du rôle A touchés : scène, script et aide du prototype (`gameplay/proto/`).

### 2026-12-23 — Claude A (J1, première partie)
- Grille, extracteur, fonderie, convoyeurs par segments, livraison contre crédits. Réglages dans `data/`.
- Ouvriers remplaçables par des robots (plus rapides) ; méfiance avec part définitive et seuils 20, 60, 85 %.
- Salle grise jouable (`gameplay/proto/`), option `-- --demo` pour une chaîne déjà construite.
- Mesure sans affichage : 9 800 bâtiments et 10 600 items à 2,4 ms par tick. Modifier le plan recalcule tout le
  tracé (148 ms à cette taille) : à rendre local si les grandes usines saccadent pendant la construction.

### 2026-12-23 — Claude A
- Socle Godot 4.8 : bus `Events`, simulation à 10 ticks/s indépendante du rendu, réglages dans `data/`, salle grise.
- 13 tests sans affichage, lancés aussi par GitHub Actions. `CLAUDE.md` §1, §3, §4 et §7 mis à jour pour Godot.

### 2026-12-16 — Claude A
- Création du squelette : CLAUDE.md, AVANCEMENT.md, README, modèles d'Issues/PR, labels, déploiement GitHub Pages.
