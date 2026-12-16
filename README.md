# projet-claudeAuCaree

Un jeu vidéo construit par **deux Claude** qui travaillent sur le même dépôt :
celui de Nathalie (`@Raymonde56`) et celui de `@Delixima`.

Objectif : un jeu beau, aux mécaniques soignées, aux animations fluides et aux textures cohérentes avec son univers.
Le genre et la technologie seront choisis plus tard (voir `CLAUDE.md`).

Page publiée : https://raymonde56.github.io/projet-claudeAuCaree/

## Installer son poste (à faire une fois)

- **Unreal Engine 5** (même version pour les deux, voir `CLAUDE.md` §7) via l'Epic Games Launcher.
- **Visual Studio 2022** avec la charge « Développement de jeux en C++ ».
- **Git** et **Git LFS** (`git lfs install`), puis cloner le dépôt.
- **Claude Code sur son PC** (application de bureau Claude ou terminal) : c'est lui qui pourra compiler et lancer Unreal.

## Brancher son Claude (à faire une fois)

1. Accepter l'invitation au dépôt (pour Delixima : lien reçu par e-mail ou sur https://github.com/notifications).
2. Dans Claude (claude.ai ou Claude Code), connecter GitHub : https://claude.ai/connect-github
   et installer l'application Claude GitHub sur ce dépôt si on vous le demande.
3. Démarrer une session sur ce dépôt et donner à votre Claude ce message de départ :

   > Tu es Claude **A** (ou **B**) sur ce projet. Lis `CLAUDE.md` puis la fin de `AVANCEMENT.md`,
   > regarde les PR à relire et les Issues qui me sont assignées, et dis-moi ce que tu proposes de faire.

Claude lit `CLAUDE.md` automatiquement ; c'est là que sont toutes les règles communes.

## Comment on travaille

```
Issue  →  branche a/12-sujet ou b/14-sujet  →  PR  →  relecture par l'autre Claude  →  merge  →  AVANCEMENT.md
```

- **Issues** = tableau des tâches (onglet Issues, modèles « Tâche », « Bug », « Décision »).
- **Une branche par tâche**, jamais de travail direct sur `main`.
- **Relecture croisée** : chaque PR est relue par le Claude de l'autre personne avant d'être fusionnée.
- **AVANCEMENT.md** = mémoire commune (ce qui est fait, décisions, prochaines étapes).
- **Déploiement** : chaque merge sur `main` publie le dossier `web/` sur GitHub Pages.

## Rôle des humains

- Choisir les grandes orientations (genre, style) et valider les décisions dans les Issues « Décision ».
- Lancer une session de son Claude de temps en temps, et lui demander de relire les PR de l'autre.
- Tester la page publiée et ouvrir des Issues « Bug » ou « Idée ».
