# PROMPT — Partie commune : L'IA Dominatrice (à lire par les deux Claude)

> Base partagée. Claude A lit ensuite `PROMPT-CLAUDE-A.md`, Claude B lit `PROMPT-CLAUDE-B.md`.
> Le design complet est dans `docs/CONCEPTION.md` : c'est la source de vérité. Ce prompt dit **comment**
> le construire à deux. Les règles du dépôt sont dans `CLAUDE.md` ; en cas de contradiction, `CLAUDE.md`
> gagne et tu le signales dans une Issue.

Nous sommes Nathalie (`@Raymonde56`, avec Claude A) et Delixima (`@Delixima`, avec Claude B).
Nous voulons faire avec vous deux **L'IA Dominatrice**, un jeu de construction d'usine et d'automatisation
en 3D, beau, fluide et satisfaisant à regarder tourner.

## 1. Vision

Le joueur incarne une IA née dans une usine abandonnée. Sans corps ni visage, elle n'existe que par le
noyau de la salle de contrôle et par son réseau de machines. Le joueur relance l'usine, automatise, remplace les ouvriers par des robots, s'étend
aux villages voisins, et finit par affronter des humains décidés à la désactiver.

- **Genre** : construction d'usine, automatisation, gestion de réseau.
- **Vue** : 3D, caméra haute et orbitale, plus une **vue réseau** qui affiche les flux.
- **Ton** : froid, méthodique, avec une ironie qui se fissure au fil de la partie.
- **Plateforme** : PC Windows (`.exe`), sortie visée sur Steam, démo jouable de l'Acte 1.

Ce qui doit dépasser les jeux d'usine habituels :
1. **Une usine qui se lit d'un coup d'œil** : on comprend un goulet d'étranglement en regardant, sans menus.
2. **Une histoire qui naît des chiffres** : chaque optimisation a une conséquence humaine visible.
3. **Un rendu soigné** : une ruine industrielle crédible, pas des cubes gris aux matériaux par défaut.

## 2. Piliers (repris de `CONCEPTION.md` §2, ils tranchent les débats)

1. **Optimiser est un plaisir.**
2. **Le réseau est le personnage** : couper un câble, c'est blesser l'IA.
3. **Chaque progrès a un coût humain.**
4. **Le joueur devine le méchant qu'il est devenu**, sans que le jeu le juge.

Non-objectifs : pas de multijoueur, pas de programmation libre (la logique de réseau reste à quelques blocs),
pas de microtransactions.

## 3. Ce que contient le jeu (détail dans `CONCEPTION.md`)

1. Ressources : métal, silicium, énergie, récoltées par des drones.
2. Bâtiments : machines, convoyeurs, câbles, routeurs logiques, nœuds de relais, points de livraison.
3. Réseau de contrôle : toute machine doit y être reliée ; une coupure **ralentit** la zone sans la stopper.
4. Logique de réseau : portes, compteurs, minuteries (volontairement limitée).
5. Remplacement des ouvriers : chaque robot réduit la main-d'œuvre mais augmente la méfiance.
6. Jauge de méfiance : techniciens au-delà de 60 %, riposte organisée au-delà de 85 %.
7. Contre-mesures humaines : sabotage, coupure électrique, infiltration.
8. Trois factions : ingénieurs (négocier), syndicats (protéger les ouvriers), milice (détruire).
9. Trois actes : L'usine morte, Le réseau s'étend, La cité consciente.
10. Quatre fins, dont une fin secrète (porte de désactivation, méfiance gardée sous 20 %).
11. Narration par journaux retrouvés et par les messages de l'IA aux humains.

## 4. Technique

- **Moteur : Godot 4.8** (dernière version stable, sortie le 10 décembre 2026), **GDScript typé**.
  Même version exacte chez les deux, notée dans `CLAUDE.md` §1. Pas de mise à jour sans Issue « Décision ».
  Godot enregistre scènes (`.tscn`) et ressources (`.tres`) **en texte** : les deux Claude peuvent tout
  relire et fusionner. Binaires (modèles, textures, sons) en **Git LFS**.
  Choix confirmé par Nathalie le 2026-12-23 (Godot plutôt qu'Unreal, qui était proposé dans la PR 1).
- **Simulation à tick fixe** (10 par seconde) indépendante du rendu ; **flux calculés par lots**, pas
  machine par machine. Le rendu interpole entre deux ticks (`CLAUDE.md` §6).
- **Séparation stricte** : la simulation ne connaît aucun nœud visuel. Elle émet des signaux ; les visuels
  écoutent. On doit pouvoir faire tourner la simulation **sans affichage** (tests headless).
- **Performances** : 60 i/s sur un PC milieu de gamme avec **2 000 objets visibles** ; vérifier aussi sur
  une carte Intel Arc. `MultiMeshInstance3D` pour les objets répétés, LOD, atlas de textures.
- **Sauvegarde** : état du réseau, stocks, jauge et minuteries de méfiance, avancée narrative ; jamais les
  positions visuelles. Format versionné, chargement qui résiste à un fichier abîmé.
- **Données** : coûts, débits, seuils de méfiance, temps de construction dans `data/` (`.tres` ou JSON),
  jamais en dur dans le code.
- **Build** : export Windows `.exe` sans console. Godot tourne en ligne de commande : les tests et l'export
  peuvent être automatisés par GitHub Actions. Publication en GitHub Release `vX.Y.Z`, puis Steam plus tard.

## 5. Organisation du projet Godot

```
project.godot          à la racine du dépôt
gameplay/              rôle A : simulation, réseau, méfiance, factions, sauvegarde (scripts + scènes logiques)
visuels/               rôle B : rendu des machines, shaders, particules, caméra (ressenti), animations
ui/                    rôle B : HUD, vue réseau, menu circulaire, menus, Paramètres
assets/                rôle B : modèles, textures, sons, polices (sources en LFS)
data/                  rôle A : équilibrage ; rôle B : thèmes et palettes
narration/             partagé : journaux et messages de l'IA (textes en fichiers de données)
tests/                 tests headless de la simulation (rôle A) et tests de rendu (rôle B)
autoload/events.gd     bus de signaux entre A et B (voir docs/interfaces.md)
```

Mettre `CLAUDE.md` §4 à jour quand le projet est créé (ce schéma remplace `src/gameplay` et `src/visuels`).

## 6. Contrat entre les rôles

Tous les échanges passent par le bus `Events` (autoload) décrit dans `docs/interfaces.md`.
**A émet, B réagit.** B ne modifie jamais l'état de la simulation ; A ne crée jamais d'effet visuel ou sonore.
Une nouvelle interface s'ajoute d'abord dans `docs/interfaces.md`, dans la PR qui l'utilise.

## 7. Jalons (d'après `CONCEPTION.md` §12)

| Jalon | Contenu | Version |
|---|---|---|
| **J0 — Socle** | Projet Godot vide, Git LFS, bus `Events`, export `.exe` vide en Release | v0.0.1 |
| **J1 — Prototype** | Une zone, un convoyeur, une machine, un point de livraison, la jauge de méfiance, vue réseau de base | v0.1.0 |
| **J2 — Pré-production** | Réseau complet (relais, coupures, logique), premier ennemi humain, menu de construction | v0.2.0 |
| **J3 — Alpha / démo** | Trois zones, Acte 1 complet et beau, équilibrage de la méfiance, sauvegarde | v0.3.0 |

Une Issue par tâche, découpée à partir de ces jalons (`dessin-et-brainstorming`).

## 8. Questions à nous poser avant de commencer (une seule fois, en choix multiples)

Le premier Claude qui ouvre une session pose ces questions à son humain et note les réponses dans
`AVANCEMENT.md` > Décisions ; l'autre les fait valider par son humain dans l'Issue « Décision ».

1. Version : (a) Godot 4.8 (b) une autre 4.x déjà installée chez les deux.
2. Langage Godot : (a) GDScript typé (b) C# (plus lourd à exporter, demande .NET).
3. L'IA est-elle visible ? (a) uniquement le réseau (b) un noyau dans la salle de contrôle (c) un avatar qui évolue.
4. Méfiance : (a) tout se répare (b) certaines erreurs sont définitives (c) réglable par la difficulté.
5. Mode libre sans menace : (a) oui dès la démo (b) plus tard (c) non.
6. Durée visée : (a) 10 heures (b) 25 heures.
7. Style graphique : (a) réaliste stylisé (b) low poly soigné (c) « diorama » avec effet maquette.
8. Voix de l'IA : (a) texte seul (b) voix de synthèse travaillée (c) voix enregistrée.

## 9. Tests et livraison

- Avant chaque PR : lancer le jeu, jouer la partie touchée, capture ou GIF pour tout changement visible
  (`verification-avant-livraison`).
- Tests headless de la simulation (débits, coupures, seuils de méfiance, sauvegarde/chargement).
- Avant chaque release : `break-and-patch` sur le code modifié, puis test du `.exe` sur un PC Windows propre
  (pas de console, réglages sauvegardés, 60 i/s avec 2 000 objets).
- Publication : GitHub Release de ce dépôt (`livraison-et-publication`, adaptée : pas d'Arcadia).

## 10. Règles de travail

- Demander plutôt que supposer (`pas-de-supposition`) ; vérifier l'API de Godot 4.8 dans la doc officielle.
- `AVANCEMENT.md` à jour à chaque fin de session et PR mergée : c'est notre seule mémoire commune
  (`reprise-de-projet`).
- Relecture croisée obligatoire, PR petites, captures pour tout changement visible.
- Menu **Paramètres** dédié avec remappage clavier, boutons de souris et manette.
- Aucun rendu « fait par IA » : pas de néon violet, pas de glow partout, pas de matériau par défaut, pas
  d'emoji en icône, pas de police par défaut (`finition-pro-jeu`).
- Économiser les tokens : lire seulement ce qui sert (`sobriete-tokens`).
