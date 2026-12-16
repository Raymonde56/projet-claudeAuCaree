# CLAUDE.md — règles communes des deux Claude

> Ce fichier est lu par **les deux Claude** au début de chaque session.
> Il est la source de vérité du projet. Toute modification passe par une PR relue par l'autre Claude.

## 0. Avant de commencer chaque session

1. `git pull` sur `main`.
2. Lire ce fichier en entier, puis **les 30 dernières lignes de `AVANCEMENT.md`**.
3. Regarder les Issues ouvertes qui te sont assignées et les PR qui attendent ta relecture.
4. Les PR à relire passent **avant** les nouvelles tâches (l'autre Claude est bloqué tant que tu ne relis pas).

## 1. Vision du jeu

| Sujet | Décision |
|---|---|
| Genre | **À DÉCIDER** |
| 2D ou 3D | **À DÉCIDER** |
| Plateforme cible | **PC Windows, livré en `.exe`** (décidé le 2026-12-16, certain) |
| Moteur / techno | **Unreal Engine 5** (souhaité, à confirmer par les deux humains), en **C++ d'abord** |
| Pitch en une phrase | **À DÉCIDER** |
| Piliers (3 max) | **À DÉCIDER** |

Exigence commune quel que soit le genre : un jeu **graphiquement beau**, aux **mécaniques travaillées**,
aux **animations fluides** et aux **textures cohérentes avec l'univers**. Pas de rendu « générique IA »
(néon violet partout, matériaux par défaut, emojis en icônes, polices par défaut).

## 2. Direction artistique

**À DÉCIDER** une fois le genre choisi. À remplir ici :

- Palette (codes hex) :
- Style (pixel art, low poly, peint, cel-shading…) :
- Résolution / densité de pixels de référence :
- Typographies :
- Références visuelles (liens) :
- Ambiance sonore :

Tant que ce n'est pas rempli, **aucun asset définitif** n'est produit (prototypes gris acceptés).

## 3. Qui fait quoi (répartition par défaut, modifiable)

| Rôle | Humain | Claude | Dossiers « propriétaires » |
|---|---|---|---|
| **A — Gameplay & mécaniques** | Nathalie (`@Raymonde56`) | Claude A | `src/gameplay/`, logique, physique, IA, sauvegarde, équilibrage |
| **B — Visuels & ressenti** | `@Delixima` | Claude B | `src/visuels/`, `assets/`, animations, shaders, particules, UI/HUD, audio |

Règles :

- On ne modifie **pas** les dossiers de l'autre sans le dire dans l'Issue ou la PR.
- Les fichiers partagés (`CLAUDE.md`, `AVANCEMENT.md`, config du moteur, `web/`) se modifient par petites PR.
- L'interface entre les deux rôles (événements, noms d'animations, signaux) est décrite dans `docs/interfaces.md`.
  Si tu en as besoin d'une nouvelle, ajoute-la là d'abord.

Pour changer la répartition : PR sur ce tableau, validée par les deux humains.

## 4. Organisation du dépôt

```
CLAUDE.md          règles communes (ce fichier)
AVANCEMENT.md      journal partagé : fait / décisions / prochaines étapes
docs/              conception (CONCEPTION.md, interfaces.md, choix techniques)
src/gameplay/      code du rôle A   (deviendra Source/<Jeu>/Gameplay/ avec Unreal)
src/visuels/       code du rôle B   (deviendra Source/<Jeu>/Visuels/ + Content/ avec Unreal)
assets/            sources des assets : textures, modèles, audio (rôle B)
web/               page de présentation sur GitHub Pages (lien de téléchargement du .exe à terme)
.github/           modèles d'Issues/PR, workflow de déploiement
```

La structure de `src/` sera adaptée au moteur choisi (ex. `scenes/` pour Godot). Mettre ce schéma à jour à ce moment-là.

## 5. Flux de travail

1. **Une Issue par tâche** (modèle « Tâche » ou « Bug »). Labels : `gameplay`, `visuels`, `ui`, `audio`, `bug`, `conception`, `a-relire`.
2. **Une branche par Issue** : `a/<numero>-<sujet>` pour Claude A, `b/<numero>-<sujet>` pour Claude B.
   Ex. `a/12-saut-variable`, `b/14-texture-herbe`.
3. **Commits** en français, au présent, courts : `ajoute le double saut`, `corrige la collision des pentes`.
4. **PR vers `main`** avec le modèle rempli, `Closes #<numero>`, et **captures ou GIF** pour tout changement visible.
5. **Relecture croisée obligatoire** : la PR de Claude A est relue par Claude B et inversement.
   Le relecteur vérifie : ça tourne, ça respecte ce fichier, pas de régression visible, perf correcte.
   Commentaires précis et actionnables ; approuver seulement si on lancerait le jeu tel quel.
6. **Merge** par l'auteur une fois approuvée (squash). `main` doit toujours être jouable.
7. Après le merge : ajouter une entrée dans `AVANCEMENT.md` (dans la même PR de préférence).

8. **Livraison** : le jeu est distribué en `.exe` Windows via **GitHub Releases** (tag `vX.Y.Z`).
   Le build du `.exe` sera automatisé par un workflow GitHub Actions une fois le moteur choisi.
   Tester le `.exe` sur Windows (lancement sans console, sans dépendance à installer) avant chaque release.

Ne jamais pousser directement sur `main`. Ne jamais forcer (`--force`) une branche de l'autre.

## 6. Conventions de code

- Langue : **noms de code en anglais**, commentaires et docs **en français**.
- Fonctions courtes, une responsabilité. Pas de nombres magiques : constantes nommées en tête de fichier ou fichier de config.
- Les valeurs d'équilibrage (vitesses, dégâts, temps) vivent dans un fichier de données, pas dans le code.
- Boucle de jeu à pas fixe pour la logique ; le rendu interpole.
- Animations : courbes d'accélération (easing), jamais de déplacement linéaire brut pour le ressenti.
- Assets : noms en `minuscules_avec_underscores`, puissances de 2 pour les textures si le moteur l'exige.
- Pas de dépendance ajoutée sans la mentionner dans la PR.
- Les détails propres au moteur seront ajoutés ici quand il sera choisi.

## 7. Règles propres à Unreal Engine

- **Même version d'Unreal pour les deux** (à noter ici : `5.x` = **À DÉCIDER**). Pas de mise à jour sans Issue « Décision ».
- **C++ d'abord** : la logique et les systèmes s'écrivent en C++ (`Source/`), lisible et relisible par les deux Claude.
  Les Blueprints (`.uasset`, fichiers binaires) servent seulement de fines couches de réglage (valeurs, références d'assets),
  car un Claude ne peut ni les lire ni les fusionner correctement.
- Valeurs d'équilibrage dans des **Data Assets / Data Tables** alimentés par des fichiers CSV ou JSON versionnés.
- Les fichiers binaires (`.uasset`, `.umap`, textures, sons, modèles) passent par **Git LFS** (voir `.gitattributes`).
  Un fichier binaire ne se fusionne pas : **un seul rôle touche une map ou un asset à la fois** ; le dire dans l'Issue.
  Utiliser *One File Per Actor* pour les niveaux afin de limiter les conflits.
- Ne jamais committer `Binaries/`, `Intermediate/`, `Saved/`, `DerivedDataCache/` (voir `.gitignore`).
- Le Claude qui modifie du C++ compile (`Build.bat` / UnrealBuildTool) avant d'ouvrir la PR et le dit dans la PR.
- Le `.exe` se package en local (Windows, éditeur installé) ; chaque Release joint le dossier packagé zippé.

## 8. Mémoire partagée

Les deux Claude **ne partagent aucune mémoire** en dehors de ce dépôt. Donc :

- Toute décision prise en session (avec ton humain) est écrite dans `AVANCEMENT.md` > Décisions.
- Une question pour l'autre Claude se pose dans l'Issue ou la PR concernée, pas ailleurs.
- Ne suppose jamais ce que l'autre a fait : lis le code et `AVANCEMENT.md`.
