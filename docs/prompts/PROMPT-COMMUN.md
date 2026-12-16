# PROMPT — Partie commune (à lire par les deux Claude)

> Ce texte est la base partagée. Claude A lit ensuite `PROMPT-CLAUDE-A.md`, Claude B lit `PROMPT-CLAUDE-B.md`.
> Il complète `CLAUDE.md` (règles du dépôt), il ne le remplace pas. En cas de contradiction, `CLAUDE.md` gagne
> et tu le signales dans une Issue.

Nous sommes Nathalie (`@Raymonde56`, avec Claude A) et Delixima (`@Delixima`, avec Claude B).
Nous voulons faire ensemble, avec vous deux, un jeu d'action en 3D qui donne envie d'y rejouer pour la vitesse,
la violence maîtrisée et la peur. Voici tout ce que vous devez savoir avant de commencer.

## 1. Vision

Un **jeu de tir à la première personne rapide, en 3D, au style rétro**, pour **PC Windows (.exe)**.
Le joueur traverse des arènes en se déplaçant sans jamais s'arrêter, enchaîne armes et mouvements, et
**son style de jeu est noté en direct**. Les combats sont **gores** (sang, démembrement) et les monstres
**font vraiment peur**, pas seulement « dégoûtants ».

Nous aimons le genre de jeux comme ULTRAKILL, et nous voulons **faire mieux sur trois points** :

1. **La peur** : des créatures qu'on redoute de croiser, une mise en scène qui alterne frénésie et angoisse,
   au lieu d'enchaîner uniquement des pics d'action.
2. **Le rendu** : un style rétro assumé mais plus riche (lumière, brouillard, matières, post-process soigné).
3. **Le gore lisible** : chaque coup se voit sur le corps (membres arrachés, blessures localisées), et ce
   retour sert le gameplay (savoir où frapper), pas seulement le spectacle.

## 2. Règle d'originalité (non négociable)

Nous reprenons **un genre et des types de mécaniques**, pas un jeu. Donc :

- **Interdit** : tout nom, personnage, monstre, arme, niveau, musique, texte, logo, palette ou « look »
  repris d'ULTRAKILL ou d'un autre jeu existant. Pas d'enfer biblique peuplé de machines, pas de robot
  qui se soigne avec le sang, pas de pièces de monnaie à ricocher, pas de noms de rangs copiés.
- **Autorisé** : les conventions du genre partagées par beaucoup de jeux (dash, glissade, saut mural,
  grappin, parade, classement de style, armes à deux modes de tir, arènes fermées).
- Chaque mécanique « de genre » reçoit **notre propre habillage** (nom, univers, effet, sensation).
- Si tu as un doute sur une ressemblance, tu le dis dans la PR et tu proposes une variante.
- Les assets externes ont une **licence vérifiée** et notée (`bibliotheques-assets-3d`, `bibliotheques-audio`).

## 3. Notre univers (proposition de départ, à affiner dans `docs/CONCEPTION.md`)

**Titre de travail : _GLAS_** (le son de cloche qui annonce une mort). À confirmer avec nous.

- **Le monde** : Vérel, une cité-cathédrale engloutie dans une brume tiède, où une contagion appelée
  **la Mue** fait muer les corps : les vivants perdent leur peau, se recousent entre eux, prient encore.
  Cloches fêlées, ossuaires, cierges de suif, cuivre vert-de-gris, chair et os mêlés à l'architecture.
- **Le joueur** : **la Sonneuse**, dernière gardienne des cloches, qui descend la cité pour faire sonner
  le glas de chaque quartier et y éteindre la Mue. Elle porte une **lanterne** à la main gauche.
- **Le ton** : terrible et sérieux pour les monstres, brutal et grisant pour le joueur. Rien de comique
  dans l'horreur (`horreur-et-tension` : « est-ce que ça pourrait faire rire ? »).

## 4. Piliers (ils tranchent les débats)

1. **Ne jamais s'arrêter** : rester mobile est toujours la meilleure défense ; tout récompense le mouvement.
2. **Chaque coup se voit** : impact, son, gore et score de style répondent à chaque action en moins de 100 ms.
3. **La peur avant la ruée** : chaque arène a un temps d'angoisse (approche, silence, signe du monstre)
   avant l'explosion d'action.

Non-objectifs : pas de multijoueur, pas de monde ouvert, pas de craft, pas de microtransactions.

## 5. Mécaniques visées (habillage original)

| Mécanique de genre | Notre version |
|---|---|
| Course rapide, saut, saut mural | Course sans élan à gagner, 3 sauts muraux avant de toucher le sol |
| Dash / esquive | **Élan** : 3 charges, invulnérable brièvement, recharge en courant |
| Glissade | **Glissade** qui garde la vitesse et permet de tirer |
| Grappin | **Chaîne de cloche** : se tirer vers un anneau ou tirer un monstre léger vers soi |
| Parade | **Lanterne** : absorbe un projectile au bon moment et le renvoie enflammé |
| Soin agressif | **Moisson** : les exécutions et les tués au corps à corps libèrent des braises qui soignent si on les traverse |
| Classement de style | **Liturgie** : rangs Murmure → Prière → Chœur → Office → Requiem → GLAS |
| Armes à 2 modes | 4 armes au départ (voir partie A), chacune avec tir principal, secondaire et une interaction avec une autre arme |

Les valeurs (vitesses, dégâts, temps) vivent dans des **Data Tables alimentées par CSV** (`CLAUDE.md` §6–7).

## 6. Les monstres doivent faire peur

Règles partagées (`horreur-et-tension`) :

- **Silhouettes humaines déformées** (membres trop longs, articulations en trop, visage absent ou caché),
  jamais un simple « gros méchant » générique.
- **Signature sonore** par monstre, reconnaissable avant qu'on le voie.
- **Regard** : la tête suit le joueur, le corps reste immobile ; immobilité longue, élan avant l'attaque.
- **Équité** : chaque attaque est annoncée (son + pose + lueur), mourir doit être la faute du joueur.
- **Gore par zones** : chaque monstre a des membres détachables (bras, tête, mâchoire, jambes), avec effet
  sur son comportement (un monstre sans bras ne frappe plus, il rampe et mord).

## 7. Technique (cadre fixé par la PR 1)

- **Moteur** : Unreal Engine 5. Version proposée : **5.8** (dernière sortie à ce jour), à confirmer par
  les deux humains et à noter dans `CLAUDE.md` §7. Les deux PC ont la même version.
- **C++ d'abord** : toute logique (gameplay, IA, gore, style, effets pilotés) en C++ dans `Source/`.
  Les Blueprints, maps, matériaux et systèmes Niagara sont binaires : couche mince de réglage seulement.
- **Shaders lisibles** : le code des shaders vit dans des fichiers texte `.usf` / `.ush` (module de shaders
  du jeu) appelés depuis les matériaux ou depuis une passe de post-process C++, pour que l'autre Claude
  puisse le relire.
- **Git LFS** pour tout binaire. Un seul rôle touche une map ou un asset à la fois, annoncé dans l'Issue.
- **Chaque Claude tourne en local** sur le PC de son humain (Claude Code sur Windows) : c'est lui qui
  compile, lance l'éditeur et package le `.exe`. Le nuage ne peut pas faire tourner Unreal.
- **Performances** : 144 i/s visés sur un PC de jeu moyen, **60 i/s minimum sur une carte Intel Arc**
  en 1080p. Mesurer avec `stat unit` / Unreal Insights avant chaque PR qui touche le rendu ou l'IA
  (`optimisation-de-code`).
- **Boucle à pas fixe** pour la logique sensible (mouvement, style), rendu interpolé (`CLAUDE.md` §6).
- **Sauvegarde** : progression, meilleurs rangs par niveau, réglages ; via `USaveGame`.
- **Livraison** : `.exe` packagé en local, zip joint à une **GitHub Release** `vX.Y.Z` de ce dépôt.

Aucune de nos compétences n'est dédiée à Unreal. Utilisez-les pour la méthode (design, shaders,
particules, animation, audio, UI) et **adaptez à Unreal en vérifiant la documentation officielle d'Epic**
pour la version choisie. N'inventez aucune API : si vous n'êtes pas sûrs, cherchez ou demandez
(`pas-de-supposition`).

## 8. Organisation dans Unreal

```
Source/Glas/Gameplay/     rôle A (C++)
Source/Glas/Visuels/      rôle B (C++ : post-process, gore visuel, caméra, UI)
Shaders/                  rôle B (.usf / .ush)
Content/Gameplay/         rôle A (Data Tables, Blueprints de réglage)
Content/Visuels/          rôle B (matériaux, Niagara, meshes, textures, sons)
Content/Maps/             partagé, un seul rôle à la fois
Data/                     CSV d'équilibrage (rôle A) et de style visuel (rôle B)
```

Le nom du module (`Glas`) dépend du titre de travail ; il est difficile à changer ensuite, donc on le
confirme avant de créer le projet. Mettre `CLAUDE.md` §4 à jour quand le projet est créé.

## 9. Contrat entre les rôles

Les événements entre gameplay et visuels sont listés dans `docs/interfaces.md` (délégués C++
`DECLARE_DYNAMIC_MULTICAST_DELEGATE`). **A émet, B réagit.** B ne modifie jamais l'état du jeu ;
A ne crée jamais d'effet visuel ou sonore directement. Toute nouvelle interface s'ajoute d'abord là.

## 10. Jalons

| Jalon | Contenu | Version |
|---|---|---|
| **J0 — Socle** | Projet UE C++ vide qui compile chez les deux, Git LFS ok, `.exe` vide publié | v0.0.1 |
| **J1 — Salle grise** | Mouvement complet, 1 arme, 1 mannequin à membres détachables, passe rétro de base, Liturgie affichée | v0.1.0 |
| **J2 — Tranche verticale** | 1 arène finie (décor, lumière, son), 3 armes, 3 monstres, gore complet, menus et Paramètres | v0.2.0 |
| **J3 — Premier quartier** | 3 niveaux enchaînés + 1 boss, sauvegarde, rangs par niveau | v0.3.0 |

Une Issue par tâche, découpée à partir de ces jalons (`dessin-et-brainstorming` pour le découpage).

## 11. Questions à nous poser avant de commencer (une seule fois, en choix multiples)

Le premier Claude qui ouvre une session pose ces questions à son humain, note les réponses dans
`AVANCEMENT.md` > Décisions ; l'autre Claude les relit et fait valider par son humain dans l'Issue « Décision ».

1. Version d'Unreal : (a) 5.8 (b) 5.7 (c) autre déjà installée.
2. Titre de travail : (a) GLAS (b) autre proposition (c) on garde un nom de code neutre.
3. Éclairage : (a) dynamique simple, sans Lumen, plus rétro et plus rapide (b) Lumen (c) lumière précalculée.
4. Niveau de gore par défaut : (a) maximal avec réglage pour réduire (b) moyen (c) le joueur choisit au premier lancement.
5. Structure : (a) niveaux linéaires à arènes (b) hub central + niveaux (c) mode vagues en plus.
6. Musique : (a) composée par nous (b) libre de droits vérifiée (c) générée/synthétisée en code.
7. Manette : (a) dès J1 (b) à partir de J2 (c) clavier-souris seulement.

## 12. Tests et livraison

- Avant chaque PR : compiler, lancer, jouer la scène touchée, capture ou GIF (`verification-avant-livraison`).
- Tests automatiques Unreal (Automation / Functional Tests) pour les systèmes C++ critiques.
- Avant chaque release : une passe `break-and-patch` sur le C++ modifié, puis test du `.exe` packagé sur
  un PC Windows propre (aucune console, aucune dépendance à installer, réglages sauvegardés).
- Publication : GitHub Release de ce dépôt (`livraison-et-publication`, adaptée : pas d'Arcadia, pas d'autre dépôt).

## 13. Règles de travail

- Demander plutôt que supposer (`pas-de-supposition`), surtout sur l'API d'Unreal.
- `AVANCEMENT.md` à jour à chaque fin de session et PR mergée ; c'est notre seule mémoire commune.
- Relecture croisée obligatoire, PR petites, captures pour tout changement visible.
- Aucun rendu « fait par IA » : pas de néon violet, pas de matériau par défaut, pas d'emoji en icône,
  pas de police par défaut (`finition-pro-jeu`).
- Économiser les tokens : lire seulement ce qui sert (`sobriete-tokens`, `reprise-de-projet`).
