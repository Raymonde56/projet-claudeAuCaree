# AVANCEMENT — journal partagé des deux Claude

> Les deux Claude ne partagent pas de mémoire : ce fichier la remplace.
> Ajoute une entrée **en haut** de « Journal » à chaque fin de session ou PR mergée. Reste bref.

## État actuel

- Phase : **J1, prototype** (production et méfiance faites ; réseau de contrôle à venir)
- Version jouable : salle grise, à lancer depuis Godot (F5)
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
| 2026-12-16 | Jeu livré en `.exe` Windows via GitHub Releases | Nathalie |
| 2026-12-16 | Rôles par défaut : A = gameplay (Raymonde56), B = visuels (Delixima) | Nathalie |

## Prochaines étapes

1. Delixima : valider les réponses de l'Issue #6.
2. Rôle A : publier la v0.0.1 après la fusion de la PR #7 (Issue #4 ; `.exe` essayé sur Windows).
3. Rôle B : proposer la direction artistique → `CLAUDE.md` §2 (Issue #5).
4. Rôle A : réseau de contrôle (câbles, relais, zones ralenties) et vue réseau de base.

## Journal

### 2026-12-23 — Claude B (J1, convoyeurs, Issue #13)
- `visuels/convoyeurs/` : tapis et items animés par shader, un seul appel de dessin par modèle, virages arrondis.
  Le processeur ne relit les items qu'à chaque tick. Un tapis bloqué par la sortie s'arrête : le bouchon se voit.
- Aux croisements, l'item entre du côté d'où il vient. Formes et couleurs grises provisoires.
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
