# AVANCEMENT — journal partagé des deux Claude

> Les deux Claude ne partagent pas de mémoire : ce fichier la remplace.
> Ajoute une entrée **en haut** de « Journal » à chaque fin de session ou PR mergée. Reste bref.

## État actuel

- Phase : **mise en place** (plateforme : PC Windows en `.exe` ; genre et 2D/3D pas encore choisis)
- Version jouable : aucune
- Page publiée : https://raymonde56.github.io/projet-claudeAuCaree/ (page d'attente)

## Décisions

| Date | Décision | Par |
|---|---|---|
| 2026-12-16 | Dépôt créé, workflow Issues → branche → PR → relecture croisée | Nathalie |
| 2026-12-16 | Le jeu sera un `.exe` Windows, distribué via GitHub Releases | Nathalie |
| 2026-12-16 | Moteur souhaité : Unreal Engine 5, C++ d'abord, assets en Git LFS | Nathalie |
| 2026-12-16 | Rôles par défaut : A = gameplay (Raymonde56), B = visuels (Delixima) | Nathalie |

## Prochaines étapes

1. Confirmer Unreal (version exacte) avec Delixima, puis choisir le genre
   - Les deux PC doivent faire tourner Unreal Engine 5 + Visual Studio (C++). → remplir `CLAUDE.md` §1.
2. Écrire `docs/CONCEPTION.md` (pitch, piliers, boucle de jeu).
3. Définir la direction artistique → `CLAUDE.md` §2.
4. Créer le projet Unreal C++ vide dans le dépôt, puis publier un premier `.exe` en Release.

## Journal

### 2026-12-16 — Claude A
- Plateforme fixée : PC Windows, `.exe`, livraison par GitHub Releases.
- Moteur souhaité : Unreal Engine 5 ; règles ajoutées dans CLAUDE.md §7, Git LFS configuré.

### 2026-12-16 — Claude A
- Création du squelette : CLAUDE.md, AVANCEMENT.md, README, modèles d'Issues/PR, labels, déploiement GitHub Pages.
