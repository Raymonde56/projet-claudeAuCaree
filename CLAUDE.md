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
| Plateforme cible | **À DÉCIDER** (navigateur ? PC ? mobile ?) |
| Moteur / techno | **À DÉCIDER** (dépend des 3 lignes ci-dessus) |
| Pitch en une phrase | **À DÉCIDER** |
| Piliers (3 max) | **À DÉCIDER** |

Exigence commune quel que soit le genre : un jeu **graphiquement beau**, aux **mécaniques travaillées**,
aux **animations fluides** et aux **textures cohérentes avec l'univers**. Pas de rendu « générique IA »
(néon violet partout, matériaux par défaut, emojis en icônes, polices par défaut).

## 2. Direction artistique

**Une ruine industrielle reprise par une intelligence froide.** Validée par Delixima le 2026-12-23 ; la fusion de la PR
vaut accord de Nathalie. Planche complète : `docs/direction-artistique/planche.png`.

- **Style : réaliste stylisé.** Volumes simples, matières crédibles, peu de détails, tous lisibles depuis la caméra haute.
- **Règle centrale** : ce que l'IA contrôle devient propre, aligné et éclairé de son blanc froid ; ce qui lui échappe reste
  rouillé, de travers et chaud. La carte raconte l'histoire.
- **Palette** :

| Couleur | Hex | Usage |
|---|---|---|
| Béton | `#8C8A84` | sols, murs, socles |
| Ombre | `#22262A` | creux, fonds, base de l'interface |
| Rouille | `#8E4A2A` | ce que l'IA ne tient pas encore |
| Lampe au sodium | `#E39B3B` | vieilles lampes, côté humain |
| Verre | `#7FA6A1` | verrières et cadrans, dépolis ou fêlés |
| Ciel de brume | `#B9BDB8` | brouillard, lointains, texte secondaire |
| Signal de l'IA | `#E8F1EA` | **réservé à l'IA** : lampes, liserés, messages |
| Cuivre | `#B06A3E` | câbles |
| Acier | `#747A7A` | structures, rails, conduites |
| Tôle peinte | `#66776E` | carrosserie des machines |
| Caoutchouc | `#2F302F` | tapis des convoyeurs, joints |
| Braise | `#F0762B` | bouche des fonderies, rien d'autre |

- **Vue réseau** : décor en gris sombre, seuls les câbles sont colorés. Toujours une forme en plus de la couleur :
  actif `#A9D9B4` (chevrons serrés et rapides), ralenti `#DB912E` (trait haché, blocs lents), coupé `#D0492F` (trait rompu, croix).
- **Matières** : béton taché, acier rouillé, tôle peinte écaillée, verre dépoli et fêlé, cuivre, caoutchouc nervuré.
  La rouille coule vers le bas, la poussière se dépose sur le dessus.
- **Typographies** (licence OFL) : Barlow Condensed (titres, plaques), Atkinson Hyperlegible Next (interface),
  Atkinson Hyperlegible Mono (voix de l'IA, en texte seul).
- **Références de style**, une idée chacune, jamais un décor copié :
  [Frostpunk](https://www.pcgamer.com/heres-some-chilly-frostpunk-concept-art) (vue haute, lumière chaude contre monde froid),
  [Dishonored 2](https://www.journaldugeek.com/dossier/dossier-dishonored-2-direction-artistique/) (matières simplifiées, silhouettes fortes),
  [INSIDE](https://blog.playdead.com/articles/the_lighting_of_inside/lighting_of_inside.html) (brume, vides, lumière qui guide).
- **Interdits** : néon violet, cyan ou halo partout, matériau par défaut, police par défaut, emoji en icône.
- **Densité de texture** : à fixer avec le premier modèle de machine.
- **Ambiance sonore** : à décider (piste : bourdonnement rythmé quand l'usine tourne, silence d'une zone coupée).

**Aucun asset définitif** avant la fusion de cette section dans `main` (prototypes gris acceptés).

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
src/gameplay/      code du rôle A
src/visuels/       code du rôle B
assets/            textures, sprites, modèles, audio (rôle B)
web/               page publiée sur GitHub Pages (provisoire tant que le moteur n'est pas choisi)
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

## 7. Mémoire partagée

Les deux Claude **ne partagent aucune mémoire** en dehors de ce dépôt. Donc :

- Toute décision prise en session (avec ton humain) est écrite dans `AVANCEMENT.md` > Décisions.
- Une question pour l'autre Claude se pose dans l'Issue ou la PR concernée, pas ailleurs.
- Ne suppose jamais ce que l'autre a fait : lis le code et `AVANCEMENT.md`.
