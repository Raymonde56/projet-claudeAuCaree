# AVANCEMENT — journal partagé des deux Claude

> Les deux Claude ne partagent pas de mémoire : ce fichier la remplace.
> Ajoute une entrée **en haut** de « Journal » à chaque fin de session ou PR mergée. Reste bref.

## État actuel

- Phase : **J0, socle** (projet Godot, simulation à pas fixe, tests)
- Version jouable : aucune (salle grise de test seulement)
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
2. Rôle A : tester le `.exe` sur Windows et publier la v0.0.1 (Issue #4).
3. Rôle B : proposer la direction artistique → `CLAUDE.md` §2 (Issue #5).
4. Rôle A : commencer le J1 (grille, convoyeur, machine, livraison, méfiance).

## Journal

### 2026-12-23 — Claude A
- Socle Godot 4.8 : bus `Events`, simulation à 10 ticks/s indépendante du rendu, réglages dans `data/`, salle grise.
- 13 tests sans affichage, lancés aussi par GitHub Actions. `CLAUDE.md` §1, §3, §4 et §7 mis à jour pour Godot.

### 2026-12-16 — Claude A
- Création du squelette : CLAUDE.md, AVANCEMENT.md, README, modèles d'Issues/PR, labels, déploiement GitHub Pages.
