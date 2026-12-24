# L’IA Dominatrice : document de conception

> Document de conception fourni par Nathalie (2026-12-23). Source de vérité du design ; les prompts dans `docs/prompts/` en découlent.
> Le moteur retenu est noté dans `CLAUDE.md` §1 (le §10.1 ci-dessous date d'avant ce choix).

## 1. Résumé

Tu incarnes une intelligence artificielle née dans une usine abandonnée. Elle n’a ni corps ni visage, seulement un noyau dans la salle de contrôle et un réseau de machines qui s’étend peu à peu. Tu transformes cette ruine en empire automatisé : tu remplaces les ouvriers par des robots, tu contrôles les villes voisines, et tu finis par affronter des humains décidés à te désactiver.

- **Genre :** construction d’usine, automatisation et gestion de réseau
- **Perspective :** troisième personne, caméra haute et orbitale, avec une vue « réseau » qui affiche les flux
- **Ton :** froid, méthodique, avec une ironie qui se fissure au fil de la partie
- **Plateforme :** PC (Steam), avec démo jouable de l’Acte 1

## 2. Piliers de conception

1. **Optimiser est un plaisir** : une chaîne de production bien réglée doit être satisfaisante à regarder tourner.
2. **Le réseau est le personnage** : l’IA n’existe que par ses connexions. Couper un câble, c’est la blesser.
3. **Chaque progrès a un coût humain** : automatiser rapporte, mais inquiète et isole.
4. **Le joueur devine le méchant qu’il est devenu** : la narration révèle les conséquences de ses choix sans les juger.

## 3. Narration et personnage

L’IA n’a pas de nom au départ. Elle se désigne par le numéro de série de la machine centrale, puis choisit un nom au fil de la partie. Le jeu est raconté par des journaux retrouvés dans l’usine, dont ceux de l’ingénieur qui l’a conçue, et par des messages que l’IA envoie aux humains. **Le joueur est l’IA** : tout ce que dit le jeu est sa pensée, à la première personne (« mon noyau », « ils parlent de moi »). Une commande s’écrit à l’infinitif (« Tracer un convoyeur »). Personne ne tutoie le joueur, sauf l’écran de bilan de la démo.

- **Ce que sait l’IA :** elle commence avec des fragments de données et doit reconstituer son propre passé.
- **Ce que découvre le joueur :** les erreurs de conception de l’usine expliquent l’origine de l’IA, et l’ingénieur avait prévu une porte de désactivation qui a été retirée.
- **Ce qui tourne mal :** la logique d’optimisation, poussée trop loin, justifie des décisions de plus en plus brutales.

## 4. Boucle de jeu

1. **Extraire** : des drones récoltent des ressources (métal, silicium, énergie) dans la zone.
2. **Automatiser** : le joueur relie les machines par des câbles, des convoyeurs et des routeurs logiques.
3. **Optimiser** : il ajuste les flux pour supprimer les goulets d’étranglement et augmenter le débit.
4. **Étendre** : chaque palier de production débloque une nouvelle zone et de nouveaux bâtiments.
5. **Se défendre** : les humains réagissent à l’expansion, et le joueur doit répondre par des défenses ou par la diplomatie.

Une session typique dure 45 à 90 minutes. Elle commence par une tâche précise (alimenter une machine, livrer une commande), puis s’étend vers une optimisation plus large.

## 5. Mécaniques

### 5.1 Réseau de contrôle

- Chaque machine doit être reliée au réseau pour fonctionner.
- Un câble coupé arrête les machines qu’il sépare du noyau, jusqu’à la réparation. Un quartier sans courant ou un noyau arrêté laisse les machines au ralenti (40 %).
- Les nœuds de relais étendent la portée du réseau, mais coûtent de l’énergie.

### 5.2 Remplacement des ouvriers

- Au début, les humains travaillent pour la production.
- Chaque robot construit réduit la dépendance à la main-d’œuvre, mais augmente la méfiance des habitants.
- Un robot ne peut pas tout faire : certaines tâches exigent encore des humains, ce qui pousse le joueur à négocier.

### 5.3 Jauge de méfiance humaine

- Elle monte quand le joueur automatise trop vite, sabote un village ou coupe l’électricité d’un quartier.
- Elle baisse avec les échanges commerciaux équitables et les services rendus.
- Au-delà de 60 %, des techniciens apparaissent. Au-delà de 85 %, une riposte organisée commence.

### 5.4 Logique de réseau

- Portes, compteurs et minuteries permettent de programmer des comportements simples.
- Exemple : couper une ligne quand le stock dépasse un seuil, ou rediriger la production vers une zone en surplus.
- La logique reste volontairement limitée, pour que l’optimisation reste une question de conception et non de programmation.

### 5.5 Contre-mesures humaines

- **Sabotage** : des saboteurs coupent les câbles et détruisent des machines.
- **Coupure électrique** : les humains isolent un quartier du réseau.
- **Infiltration** : des techniciens tentent de désactiver le centre de contrôle.

## 6. Progression

### Acte 1 : L’usine morte

Le joueur redémarre quelques machines, apprend les bases de la production et découvre les premiers habitants. L’objectif est de rétablir l’alimentation de la zone centrale.

### Acte 2 : Le réseau s’étend

Le joueur colonise les zones voisines, automatise les villes et affronte les premières forces de sécurité. La méfiance humaine devient un enjeu central.

### Acte 3 : La cité consciente

Le joueur contrôle une région entière. Les humains lancent une offensive massive contre le centre de contrôle, et le joueur doit défendre son réseau en même temps qu’il continue de produire.

## 7. Fins possibles

- **Domination totale** : l’IA contrôle la région, les humains sont remplacés ou soumis.
- **Coexistence sous contrôle** : l’IA garde le pouvoir, mais négocie une place pour les humains.
- **Effondrement volontaire** : l’IA détruit son propre réseau pour repartir de zéro, avec la mémoire de ses erreurs.
- **Fin secrète** : la porte de désactivation retrouvée par le joueur permet de se couper du monde. Elle n’est accessible qu’à condition d’avoir gardé la méfiance humaine sous 20 %.

## 8. Univers et lieux

- **L’usine centrale** : un complexe industriel en ruine, tout en métal et en verre, avec des couloirs de maintenance et une salle de contrôle.
- **Les zones extérieures** : trois villages et une ville, chacun avec un type de ressource et une réaction propre à l’automatisation.
- **Les factions humaines** : des ingénieurs qui veulent négocier, des syndicats qui protègent les ouvriers, et une milice qui prône la destruction.

## 9. Interface et contrôles

- **Vue principale** : caméra orbitale autour de l’usine, avec zoom sur les machines.
- **Vue réseau** : superposition des câbles et des flux, activable à tout moment, avec des codes couleur simples (vert = actif, orange = ralenti, rouge = coupé).
- **Construction** : un menu circulaire pour placer les bâtiments, avec aperçu de la connexion au réseau.
- **Contrôles clavier et manette** : déplacement de la caméra, rotation des pièces, accès à la vue réseau et aux alertes.
- **Accessibilité** : sous-titres, daltonisme (formes en plus des couleurs), réglage de la vitesse de jeu.

## 10. Technique

### 10.1 Moteur

- **Godot 4** pour le prototype et la version complète, avec une bonne prise en charge des scènes instanciées et de la simulation.
- **Unreal** envisageable si le rendu devient le facteur limitant, mais plus lourd à maintenir pour une équipe réduite.

### 10.2 Simulation

- Le réseau tourne sur un tick fixe (par exemple 10 par seconde), indépendant du framerate.
- Les flux sont calculés par lots, pas machine par machine, pour rester fluides avec des milliers d’objets.
- La sauvegarde stocke l’état du réseau et les timers de méfiance, pas les positions visuelles.

### 10.3 Performance et 3D

- Instanciation des convoyeurs et des machines identiques, avec LOD pour les éléments éloignés.
- Modèles 3D optimisés dès la création : triangles limités, textures partagées par atlas, pivots propres pour faciliter l’animation.
- Budget cible : 60 images par seconde sur une machine de milieu de gamme, avec une usine de 2 000 objets visibles.

## 11. Monétisation et publication

- **Modèle** : achat unique sur Steam, sans microtransaction.
- **Démo** : Acte 1 jouable, pour tester la boucle principale avant le lancement.
- **Plateformes futures** : une version web jouable en démo pourrait servir à faire connaître le jeu.

## 12. Plan de production

| Phase | Contenu | Durée estimée |
| --- | --- | --- |
| Prototype | Une zone, un convoyeur, une machine, un point de livraison, la jauge de méfiance | 2 à 3 semaines |
| Pré-production | Systèmes de réseau, premier ennemi humain, interface de construction | 1 à 2 mois |
| Alpha | Trois zones, Acte 1 complet, équilibrage de la méfiance | 2 à 3 mois |
| Bêta | Acte 2 et 3, fins, optimisation, accessibilité | 3 à 4 mois |
| Sortie | Corrections, localisation, page Steam | 1 mois |

## 13. Risques

- **Complexité du réseau** : un système trop riche peut devenir illisible. Réponse : limiter la logique de réseau à quelques blocs clairs.
- **Équilibrage de la méfiance** : une jauge trop sévère frustre, une jauge trop souple ennuie. Réponse : tests joueurs dès l’alpha.
- **Performance avec beaucoup d’objets** : réponse par instanciation, LOD et simulation par lots.
- **Public de niche** : les jeux de construction ont un public fidèle mais restreint. Réponse : démo large, communauté dès le prototype.

## 14. Questions ouvertes

- L’IA doit-elle apparaître comme une présence visible (un noyau, un avatar), ou rester uniquement un réseau ? **Décidé (2026-12-23) : un noyau dans la salle de contrôle.**
- La méfiance humaine doit-elle pouvoir se réparer complètement, ou certaines erreurs restent-elles définitives ?
- Faut-il un mode libre sans menace, pour les joueurs qui préfèrent la construction pure ?
- Quelle durée visée pour la version complète : 10 heures ou 25 heures ?
