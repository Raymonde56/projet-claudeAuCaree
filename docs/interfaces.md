# Interfaces entre gameplay (A) et visuels (B)

> Contrat entre les deux rôles. Ajoute une ligne **avant** d'utiliser une nouvelle interface.
> Avec Godot : signaux de l'autoload `Events` (`autoload/events.gd`). **A émet, B réagit** ; B ne modifie jamais l'état de la simulation.
> Les signaux sont déclarés dans `Events`, mais rien ne les émet encore. Lignes « proposé » : données à confirmer quand le code existe.

| Nom (signal) | Émis par | Utilisé par | Données | Notes |
|---|---|---|---|---|
| `building_placed` | A | B (pose animée, son) | id, type, cellule, rotation | proposé |
| `building_removed` | A | B (démontage, poussière) | id, cause (joueur, sabotage) | proposé |
| `build_preview_changed` | A | B (fantôme, ligne réseau) | type, cellule, état (valide, invalide, non relié) | proposé |
| `machine_state_changed` | A | B (animation, son, lumière) | id, état (repos, marche, ralentie, panne) | proposé |
| `flow_updated` | A | B (items sur convoyeurs, vue réseau) | id du segment, débit, contenu | par lots, à chaque tick |
| `network_link_changed` | A | B (vue réseau, grésillement) | id du lien, état (actif, ralenti, coupé) | proposé |
| `zone_power_changed` | A | B (lampes qui s'éteignent, silence) | zone, alimentée ou non | proposé |
| `delivery_completed` | A | B (retour visuel, son) | point, ressource, quantité | proposé |
| `mistrust_changed` | A | B (jauge, musique) | village ou global, ancienne et nouvelle valeur | proposé |
| `mistrust_threshold_crossed` | A | B (alerte, ambiance) | seuil (60, 85, 20), sens | proposé |
| `human_action_started` | A | B (alerte, animation du personnage) | type (sabotage, coupure, infiltration), position | proposé |
| `story_entry_unlocked` | A | B (lecteur de journaux, message de l'IA) | id du texte, type (journal, message) | proposé |
| `act_changed` | A | B (lumière, musique, titre) | acte | proposé |
