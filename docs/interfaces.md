# Interfaces entre gameplay (A) et visuels (B)

> Contrat entre les deux rôles. Ajoute une ligne **avant** d'utiliser une nouvelle interface.
> Avec Godot : signaux de l'autoload `Events` (`autoload/events.gd`). **A émet, B réagit** ; B ne modifie jamais l'état de la simulation.
> « émis » : le signal fonctionne déjà. « proposé » : déclaré dans `Events`, données à confirmer quand le code existe.

| Nom (signal) | Émis par | Utilisé par | Données | Notes |
|---|---|---|---|---|
| `building_placed` | A | B (pose animée, son) | id, type, cellule, quarts de tour (0 = est, sens horaire) | émis |
| `building_removed` | A | B (démontage, poussière) | id, cause (`player`) ; une machine sabotée reste en place, voir `broken` | émis |
| `building_rotated` | A | B (rotation) | id, quarts de tour | émis |
| `operator_changed` | A | B (ouvrier ou robot au poste) | id de la machine, `human` ou `robot` | émis |
| `build_preview_changed` | A | B (fantôme, ligne réseau) | type, cellule, état | proposé ; `FactorySystem.check_placement()` donne déjà l'état : `valid`, `out_of_zone`, `occupied`, `no_deposit`, `too_expensive` |
| `machine_state_changed` | A | B (animation, son, lumière) | id, état (`idle`, `running`, `slowed`, `unlinked` = à l'arrêt : jamais reliée, ou câble retiré par le joueur, `broken` = épave) | émis ; un générateur émet aussi `broken`, puis `idle` une fois réparé |
| `flow_updated` | A | B (vue réseau) | id du segment, items sortis par seconde, nombre d'items | émis une fois par seconde |
| `network_link_added` | A | B (câble qui se tend) | id du câble, id des deux bâtiments | émis |
| `network_link_removed` | A | B (câble retiré) | id du câble | émis |
| `network_link_changed` | A | B (vue réseau, grésillement) | id du câble, état (`active`, `slowed` = surcharge, `isolated` = plus relié au noyau, `cut`) | émis ; un câble naît `isolated`, son premier état suit au tick suivant |
| `network_energy_changed` | A | B (jauge, bourdonnement) | énergie produite, énergie consommée | émis |
| `core_state_changed` | A | B (noyau qui s'éteint, silence) | en marche ou non | émis quand un technicien arrête le noyau, puis à son redémarrage |
| `zone_power_changed` | A | B (lampes qui s'éteignent, silence) | id du quartier (`Zone.districts`), alimenté ou non | émis quand un quartier s'éteint vraiment, puis au retour du courant ; rien si un générateur le garde alimenté |
| `delivery_completed` | A | B (retour visuel, son) | id du point, ressource, quantité | émis |
| `sort_rule_changed` | A | B (enseigne du trieur) | id, côté, règle (ressource, `sort_rest` ou `sort_closed`) | émis |
| `gate_state_changed` | A | B (battant de la porte, son) | id, état (`open`, `closed`, `diverted` = à droite) | émis |
| `logic_signal_changed` | A | B (voyant, impulsion sur le fil) | id du compteur ou de la minuterie, actif ou non | émis |
| `logic_wire_changed` | A | B (fil de signal) | id de la porte, id de la source (0 : plus de fil) | émis |
| `logic_setting_changed` | A | B (affichage du réglage) | id du bloc, seuil en items ou durée en secondes | émis |
| `mistrust_changed` | A | B (jauge, musique) | `global` (villages plus tard), ancienne et nouvelle valeur en % | émis ; part définitive dans `MistrustSystem.scar` |
| `mistrust_threshold_crossed` | A | B (alerte, ambiance) | seuil (20, 60, 85), vrai si la méfiance monte | émis |
| `human_action_started` | A | B (alerte) | type (`sabotage` = câble, `destruction` = machine, `blackout` = coupure annoncée, `infiltration` = technicien, `assault` = milice, `offensive` = vague du dernier chapitre), cellule d'entrée ou centre du quartier | émis |
| `human_state_changed` | A | B (animation du personnage) | id, état (`approaching`, `cutting`, `breaking` = frappe une machine ou un camion, `fleeing`, `gone` ; technicien : `approaching`, `disabling`, `leaving`, `gone` ; milicien : `approaching`, `breaking`, `retreating`, `gone`) | émis ; à `gone`, retirer le personnage |
| `house_state_changed` | A | B (fenêtres qui s'allument ou s'éteignent) | id de la maison, état (`waiting` = jamais éclairée par l'usine, `served`, `outage` = panne, `empty` = la famille est partie) | émis |
| `family_moved` | A | B (départ ou retour d'une famille, son) | id de la maison, vrai si elle part | émis ; à illustrer : personne ne se déplace encore à l'écran |
| `house_outage_blamed` | A | B (alerte, son) | id de la maison restée trop longtemps en panne | émis une fois par panne |
| `union_phase_changed` | A | B (drapeau, banderoles, son) | `calm`, `notice` (préavis), `strike` (grève) | émis ; en grève, les machines tenues par des ouvriers passent à `idle` |
| `union_agreement_changed` | A | B (signature, alerte) | accord signé ou rompu | émis |
| `inspection_phase_changed` | A | B (son, arrivée des ingénieurs) | `rest`, `notice` (contrôle annoncé) | émis ; critère dans `InspectionSystem.criterion` |
| `inspection_ended` | A | B (tampon, son) | critère, résultat : `passed`, `failed`, `forged` (faux rapport accepté), `exposed` (découvert) | émis |
| `militia_phase_changed` | A | B (tocsin, lumière) | `watch` (relève en cours), `warning` (assaut annoncé), `assault` | émis |
| `militia_shift_ended` | A | B (alerte, son) | vrai si la relève finit par un assaut | émis |
| `pylon_fired` | A | B (arc électrique, son) | id du pylône, id du milicien touché | émis |
| `offensive_phase_changed` | A | B (lumière, tocsin) | `idle`, `warning` (vague annoncée), `wave` | émis ; dernier chapitre |
| `offensive_wave_ended` | A | B (alerte, son) | vrai si le noyau a tenu | émis |
| `order_phase_changed` | A | B (marché, son) | `pause`, `offered` (demande proposée), `accepted` | émis dès qu'un marché est sur la carte |
| `work_stage_finished` | A | B (étape de chantier fêtée) | identifiant du chantier, étapes finies, ouvrage en service | émis |
| `order_finished` | A | B (livraison fêtée ou déception) | identifiant de la commande, tenue ou manquée | émis |
| `upgrade_bought` | A | B (noyau qui change, son) | identifiant de l'amélioration | émis |
| `challenge_completed` | A | B (fête, son) | identifiant du défi réussi | émis |
| `objective_completed` | A | B (son, retour visuel) | id de l'objectif franchi | émis ; l'objectif suivant est déjà en place dans `SimulationRunner.story` |
| `story_entry_unlocked` | A | B (lecteur de journaux, message de l'IA) | id du texte, type (`message`, `journal`, `ending` = fin du chapitre) | émis ; le texte est le dernier de `story.unlocked` |
| `journal_reached` | A | B (lanterne qui s'éclaire, repère à cliquer) | id du journal | émis une fois par journal et par partie ouverte ; `story.open_journal(id)` le lit |
| `dilemma_offered` | A | B (bouton sous l'objectif, personnage qui attend) | id de la question | émis une fois par question et par partie ouverte ; `story.get_dilemma()` la donne |
| `dilemma_answered` | A | B (réaction du personnage) | id de la question, id de la réponse | émis ; définitif, enregistré dans `story.answers` |
| `act_changed` | A | B (lumière, musique, titre) | acte | proposé |

## Sons

- `Sounds.play(&"nom")` joue un son partout pareil, `Sounds.play_at(&"nom", point)` le pose dans l'usine. Les boutons sonnent seuls.
- Ajouter un son : `assets/audio/sons/nom.ogg` (ou `nom_1.ogg`, `nom_2.ogg`… pour des versions tirées au hasard), puis son réglage dans `data/sounds.json` s'il en faut un.
- `WorldSounds` (`visuels/son/world_sounds.gd`) relie les signaux d'`Events` aux sons et dit à `Sounds.music` ce que vit l'usine.

## Lecture directe de la simulation

Pour dessiner les items, B **lit** l'usine à chaque image, sans jamais la modifier :

- `SimulationRunner.factory.segments` : les segments de convoyeurs (`items` : ressources, de la sortie vers l'entrée).
- `segment.get_positions(SimulationRunner.simulation.get_interpolation())` : positions déjà interpolées, donc fluides.
- `segment.get_path_point(position)` : point du tracé en cellules, virages compris.
- Appeler `factory.update_layout()` avant de lire, pour que les constructions faites en pause apparaissent.
- Aiguillages (`building.is_junction()` : fusionneurs, répartiteurs, trieurs) : un segment d'une cellule chacun.
  `building.get_item_sides(i)` donne le côté d'entrée et le côté de sortie de l'item `i` de `segment.items`. Côtés en quarts de tour
  depuis l'avant, dans le sens horaire (0 avant, 1 droite, 2 arrière, 3 gauche) ; `building.get_direction_of(côté)` les met sur la carte.
  Côtés d'un type : `type.input_sides`, `type.output_sides`, `type.sorted_sides`. Exemple : `visuels/convoyeurs/junctions_view.gd`.
- Tri : `building.sort_rules` (côté -> ressource, `sort_rest` ou `sort_closed`), à changer avec `factory.set_sort_rule(id, côté, règle)`.
  `building.jammed_side` : côté qui coince depuis 2 s, sinon -1.
- Roue de construction : `RadialMenu.GROUPS` range les variantes d'une case dans un second anneau (une colonne par pièce, une ligne par
  taille) ; la case elle-même reste un choix (`conveyor`). Une
  nouvelle pièce d'aiguillage s'ajoute là et dans `RadialMenu.SWITCHES`.
- Fenêtre de tri : `SortPanel` (`ui/tri/`) ne modifie rien, elle émet `rule_chosen(côté, règle)` ; `gameplay/proto/proto_sort_view.gd` l'applique.
- Outil « Démonter » (`RadialMenu.DEMOLISH`) : `gameplay/proto/demolisher.gd`, clic tenu.
- `building.is_refused` : ce tapis bute sur un tapis déjà alimenté et ne livre plus ; il lui faut un fusionneur.
- L'item de tête d'une file arrêtée peut attendre jusqu'à 40 unités avant le bout, derrière celui du segment suivant.
- `building.feeders` et `building.next_feeder` : à un croisement, le dernier fournisseur servi est juste avant `next_feeder` ;
  le rendu s'en sert pour faire entrer l'item du bon côté.

Exemple complet : `visuels/convoyeurs/conveyors_view.gd`.

Pour le transport (cartes avec des routes, Issue #105) : `SimulationRunner.transport.lines` ; une `TransportLine` a `from` et `to` (quais), `road`
(cellules de route) et `trucks`. `truck.position` fait le tour de la ligne : 0 au départ, `line.get_length()` à l'arrivée, le double au retour ;
interpoler depuis `truck.last_position`. `truck.state` (`Truck.WAITING`, pas encore sur la route, puis `LOADING`, `LOADED`, `UNLOADING`, `RETURNING`) et
`truck.count_cargo()`. Signaux : `truck_state_changed(ligne, camion, état)` et `transport_line_changed(ligne)`. Routes et terrains : `zone.roads`, `zone.sites`.
Exemple complet : `visuels/transport/transport_view.gd`. Nouveau : `zone.site_names` (noms des terrains, dans l'ordre de `zone.sites` ; le premier est
l'usine) et `line.spec.dock_seconds`. À l'écran, un camion suit `LineRoute` et non les cellules : devant un quai, une cour (trois cellules de route de large, la
route qui en sort en face) lui laisse la place de manœuvrer et de reculer jusqu'au quai. Sans cour, il fait demi-tour sur place. La fin de la marche arrière
déborde sur l'arrêt (`LineRoute.BACKING_SHARE` de `dock_seconds`) : raccourcir cet arrêt accélère la manœuvre à l'écran. `gap` fixe où attend le suivant.
`zone.site_kinds` : décor de chaque terrain, lu dans le champ facultatif `kind` de `sites` (`"factory"` : charpente et pans de mur ; `"quarry"` :
gravier et gradins de roche, hors de la carte seulement ; `"village"` : herbe, sentiers des portes au marché, potagers sur des cellules libres,
clôtures, arbres et ruines hors de la carte). Sans ce champ, un terrain garde ses bords simples.

Conducteurs (Issue #137) : `truck.is_self_driven` (l'IA conduit), `line.count_self_driven()`, `transport.self_driving_cost`. Le joueur agit par
`replace_driver(ligne)` et `rehire_driver(ligne)`, un camion à la fois ; `Events.transport_line_changed` suit. À l'écran, `TruckModel.show_self_driven()`
allume une lampe blanche sur la cabine, provisoire.

Trains : mêmes conducteurs et mêmes grèves que les camions (`line.is_rail`). Ni barrage ni sabotage : `break_truck()` les ignore.

Pannes (Issue #140) : `truck.is_broken`, `line.count_broken()`, `transport.repair_truck(camion)`, `transport.get_repair_cost()`. Signal
`truck_broken_changed(ligne, camion, en panne)`. Un saboteur qui vise un camion a `saboteur.truck` ; `saboteur.is_breaker()` dit s'il porte une masse.
À l'écran, `transport_view.get_truck_transform(camion)` donne sa place ; `TruckModel.show_broken()` penche la caisse et pose une pointe rouge, provisoire.

Barrages (Issue #135) : `SimulationRunner.roadblocks` ; `phase` (`RoadblockSystem.OPEN`, `BLOCKED` ou `WAVE`, route fermée par une vague), `cell` (cellule
fermée), `time_left`, `get_price()`. Le joueur agit par `pay()` et `force()`. Signaux : `road_blocked_changed(cellule, fermée)` et `roadblock_ended(résultat)`. `time_left` négatif : la milice cherche une place entre les camions.
Les camions s'arrêtent à `TransportSystem.BLOCK_GAP` cellules, dans les deux sens. Affichage provisoire à reprendre par le rôle B :
`gameplay/proto/proto_roadblock_view.gd`, avec des modèles existants. Pendant une grève (`factory.is_on_strike`), les camions finissent leur trajet et restent à quai.

Les cartes de l'histoire ont toutes des routes et des sites ; celles du mode libre (`zone_free_*.json`) sont à part. `zone.get_view_center()` : où la
caméra commence, au milieu de l'usine.

Plusieurs lieux (essai, `zone_region.json`) : `zone.region`, facultatif, place chaque site sur une feuille de 160 sur 90 (`places`), avec le tracé des
routes et des rails. La simulation reste une seule grille : les sites y sont seulement trop loin pour se voir. `RegionView` (`ui/region/`) ouvre la
maquette de la région (touche M), `RegionView.travel(lieu)` déplace la caméra, `RegionPlan` dit où dessiner un camion. La maquette elle-même est dans
`visuels/region/` : `RegionTerrain` (relief, puits), `RegionModel` (bâtiments, routes, camions, lus dans la simulation), avec son propre monde 3D.

Trains (même essai) : `zone.rails`, facultatif, bandes de deux cellules, l'évitement au bord des sites puis la voie principale. Une gare (`station`)
est un quai tourné vers la voie. `TransportLine.is_rail` distingue une ligne de train, `line.spec` donne ses réglages (`VehicleSpec`), et
`Events.rail_restored` annonce la remise en état. `RailView` (`visuels/transport/`) montre voie et trains dans les lieux, `RegionModel` sur la maquette.

Campagne (même carte) : `OpenLand` (`visuels/transport/`) pose collines, arbres et ruines hors de la carte, herbes et pierres basses entre les sites. Il se
lit dans `zone.sites`, `zone.rails` et les routes ; une cellule construite (`Events.building_placed`) perd ses plantes. Rien à fournir côté simulation.

Veines (`veins` dans un `zone_*.json`, facultatif) : `zone.veins` liste les cellules qui s'épuisent, `factory.get_vein_left(cellule)` ce qu'il en reste sur
`zone.vein_amount`, `factory.is_vein_empty(cellule)` si elle ne donne plus que `zone.vein_left_share` de son débit. Signal : `deposit_depleted(cellule)`.

Pour l'argent : `factory.accounts.get_full_items(id du point de livraison)` donne les ressources payées au prix réduit en ce moment ;
`factory.catalog.demands` (unités par minute et par quai au prix fort), `surplus_share`, `wage_per_minute` et `wage_floor` sont les réglages.
Pour un objectif à tenir : `objective.hold_seconds` (0 : l'atteindre suffit) et `story.get_hold_left()`. Il peut aussi demander de garder d'autres mesures pendant ce temps : `objective.conditions` (mêmes champs que les défis) et leurs noms, dans le même ordre, `objective.condition_labels`. Dans les fichiers, c'est le champ facultatif `while`, côté `data/` et côté `narration/`. Un objectif `rate` compte par minute.

Pour les machines : `visuels/machines/machines_view.gd` lit `building.state`, `building.operator`, `building.network_speed`,
`network.is_cabled(bâtiment)` et `network.is_core_enabled()`. Un nouveau bâtiment ou une nouvelle ressource dans `data/factory.json` demande un modèle
`assets/modeles/<identifiant>.glb` (un test le vérifie). Entre visuels : `MachinesView.control_map` dit ce que l'IA tient, et
`MachinesView.set_lamp_level(id, niveau)` baisse les lampes d'un bâtiment (0 = éteintes) sans changer son état.

Pour la vue réseau : `SimulationRunner.network.links` (câbles : `from`, `to`, `state`), `is_online(bâtiment)`,
`get_energy_ratio()` (vitesse du réseau, de 0 à 1), `get_energy_balance()` (consommation et production qui la fixent),
`severed_machines` (machines coupées du noyau), `get_cut_speed()` (leur vitesse, 0 : un câble coupé arrête ; `dark_speed` dans `network.json` règle le ralenti d'un quartier éteint ou d'un noyau arrêté), et `find_link_target(type, cellule)` pour l'aperçu du futur câble.
`get_distance_to_core(bâtiment)` : du plus petit au plus grand en s'éloignant du noyau (-1 : non relié).
`is_sheltered(bâtiment)` : vrai si aucune coupure en amont ne peut l'éteindre à elle seule.
`get_energy(bâtiment)` : énergie produite (positive) ou consommée (négative), pour la charge des câbles.
Appeler `network.update_network()` avant de lire. Exemple : `visuels/reseau/network_view.gd`.

Pour s'accrocher à un câble (étincelles, pince) : `CableRoutes.new(usine).get_path(câble)` rend un `CablePath`. `get_point(u)` va de `from` (0)
à `to` (1), `get_cut_ends()` donne les deux bouts d'un câble rompu, `is_raised()` dit s'il enjambe une machine. Même calcul que
`cable_curve.gdshaderinc` : changer les deux ensemble. Un nouveau bâtiment câblable ajoute la place de sa borne (`CORNERS`) et sa hauteur (`TOPS`)
dans `cable_routes.gd`.

Pour les saboteurs : `SimulationRunner.sabotage.saboteurs` (`id`, `state`, `work_left`, `link` ou `building` visé) et
`saboteur.get_position(interpolation)`, en cellules. Projecteurs : bâtiments `floodlight`, allumés si
`network.is_online(bâtiment)`, portée `sabotage.light_range`. Exemple : `visuels/personnages/visitors_view.gd`.

Pour l'infiltration : `SimulationRunner.infiltration` (`technician` ou null, `get_work_progress()`, `core_down_left`). Saboteurs et
technicien partagent la même suite d'identifiants et `get_position(interpolation)` (classe `Visitor`).

Pour les personnages : `visuels/personnages/figures_view.gd` les dessine tous. Un nouveau personnage demande un modèle dont chaque
sommet porte son membre dans UV.y, le membre voisin et sa part dans UV2, bras écartés de 40° (`body()` dans `assets/modeles/source/construire.py`, corps libre dans `humain.py`), et ses
mouvements dans `figure_clips.gd`. Pour une main : position de la prise (`hand_l`), direction du pouce le long du manche (`thumb_l`), des
doigts (`point_l`) et fermeture de 0 à 1 (`grip_l`) ; tout ce qui est tenu a un rayon de 9 mm (`GRIP`).
`footing.gd` donne l'emprise des machines, des tapis et des câbles ; `work_stance.gd` y choisit une place dégagée. L'ouvrier remplacé qui s'en va à pied n'existe qu'à l'écran : `sabotage.paths.find_path_out()` lui donne son chemin.
`FiguresView.visitors.get_hit_point(id)` donne le point réellement frappé par une masse, pour les étincelles.
Pour un milicien : `MachineEffects.find_militia_hit_point`, branché sur `get_hit_point(id)` de `proto_militia_view.gd`.
La coupe d'un câble n'a pas de pose fixe : `PoseAtlas.fit_cut(hauteur, pente, approche)` calcule le geste pour le point du tracé choisi par `WorkStance.to_cut`.
Un coup de masse non plus : `HammerStrikes` cherche le point de frappe sur la vraie surface du modèle (`MachineShape`), `WorkStance.to_hit` choisit la place,
`stance.fit_clip()` donne le geste et `stance.hit_point` le point touché. Un nouveau bâtiment cassable n'a rien à déclarer.
Le noyau garde une vis à `WorkStance.CORE_SCREW` sur chaque côté, pour les techniciens.

Pour les coupures : `SimulationRunner.blackout` (`phase`, `district`, `time_left`, `is_dark`), `has_backup(quartier)` et
`network.is_dark(bâtiment)`. Un quartier a un `area` en cellules. Exemple : `gameplay/proto/proto_district_view.gd`.

Pour la logique : `SimulationRunner.logic.sources` (compteurs et minuteries : `active`, `get_setting()`), `get_count(source)`
et `wires` (porte -> source). Une porte (`building.is_gate()`) transporte ses items dans un segment d'une cellule : elle
apparaît donc dans `factory.segments`. Pour savoir par où sortent les items d'un bâtiment, lire
`get_exit_direction()` et non `rotation_steps` : une porte déviée sort à sa droite. Exemple : `gameplay/proto/proto_logic_view.gd`.

Pour l'histoire : `SimulationRunner.story` (null dans la salle d'essai) donne `get_objective()` (`title`, `hint`, `amount`, `unlocks`),
`get_progress()`, `unlocked` (textes reçus), `hidden_journals` (journal pas encore lu -> cellule) et `reached_journals` (ceux que le réseau
atteint : `open_journal(id)` ouvre le journal, qui arrive alors par `story_entry_unlocked`). `factory.locked` : bâtiments pas encore
débloqués, refusés par `check_placement()` avec l'état `locked`. Textes dans `narration/`, conditions dans `data/story.json`.

Pour lire un journal : `JournalReader` (`ui/journal/`), ouvert par `open_journal(texte)` du menu, arrête le jeu et se joue avec `show_at(secondes)`.
Les journaux qui attendent sont dessinés par `visuels/journaux/journals_view.gd`, leur repère à cliquer par `JournalMarker`.
Un nouveau journal demande un identifiant unique dans toute l'histoire ; son image, facultative, va dans `assets/illustrations/journaux/`.

Pour les chapitres : `SimulationRunner.get_chapter()`, `get_chapter_title()`, `has_next_chapter()` et `open_next_chapter()`. La carte
suivante s'ouvre dans une scène intermédiaire (`gameplay/proto/proto_chapter.tscn`), jamais pendant qu'une vue existe.
Le jeu reprend ensuite par la cinématique (`visuels/cinematique/`) : `ChapterPlan` la déduit de `SimulationRunner.get_previous_zone()` et de la
nouvelle zone, sans réglage par chapitre. Un nouveau quartier se range à droite ou en dessous de l'ancienne carte ; son bâtiment vedette est le
premier de `ChapterPlan.HEROES` qu'il contient. Pendant ce temps, `Simulation.hold(systèmes)` suspend les habitants et l'usine continue.

Pour changer de scène : `SceneTransition.leave(action, secondes, plongée)` (autoload, `visuels/transitions/`), jamais
`change_scene_to_file()` seul. L'action part dans le noir, puis la scène suivante se découvre. `SceneTransition.level` va de 0 (visible) à
1 (noir) : caméras et interfaces le lisent. Un clic ou une touche accélère. Une scène qui a son propre voile noir appelle `clear()`.

Pour le village : `SimulationRunner.village` donne `get_houses()`, `get_house_state(maison)` et `count_served()`. Le marché est un
bâtiment `market`. Gisements : `zone.deposits` (métal), `zone.silicon_deposits` et `zone.sand_deposits` (facultatif), ou `zone.get_cells(ressource)`. `visuels/machines/village_view.gd`
règle les fenêtres des maisons, le drapeau du syndicat et la lampe des pylônes avec `MachinesView.get_model(id)` : `is_dark` éteint un
modèle selon l'état du bâtiment, `get_part(&"Flag")` donne une pièce à part.

Pour les verriers (chapitre 5) : `SimulationRunner.craft` donne `is_present()`, `is_home(maison)`, `count_families()`, `count_homes()` et
`get_skill()` (vitesse donnée aux fours tenus par un ouvrier). La vitesse d'une machine se lit par `factory.get_operator_speed(machine)`, qui en
tient compte. Réglages : `data/craft.json`. Une cinématique sans portail montre un nouveau village si la carte garde sa taille
(`ChapterPlan.has_newcomers`). `Events.family_moved(maison, part)` : la simulation change la maison tout de suite, `FamiliesView` montre ensuite
le trajet, et `is_awaited(maison)` dit si la famille est encore en chemin.

Pour l'interface : `ui/hud/game_hud.gd` reçoit l'état à chaque image (`show_status`, `show_energy`, `show_hint`…) et émet `tool_chosen`.
`show_message(texte, menace)` ajoute une alerte. Un nouveau bâtiment constructible demande son nom et son rôle dans `ui/ui_texts.gd`,
sa place dans `RadialMenu.FAMILIES` et son icône (`ui/outils/render_icons.tscn`) ; un test le vérifie. La jauge lit les seuils de
`data/mistrust.json` et attend trois seuils, un par maison à éveiller. Polices et styles de texte : `ui/theme/theme.tres`, appliqué partout.

Pour le syndicat : `SimulationRunner.union` donne `is_present()`, `phase`, `time_left`, `is_signed`, `quota` et `check_agreement()`.

Pour les ingénieurs du barrage : `SimulationRunner.inspection` donne `is_active()` (centrale reliée), `phase`, `time_left`, `criterion`,
`trust`, `trust_maximum`, `is_met()`, `get_measure()`, `get_text()`, `get_dam_energy()` et `check_forgery()`. Bâtiments : `dam`, `office`.
Un câble entre deux `mast` va jusqu'à `NetworkSystem.mast_span` cellules ; tout autre câble garde la portée ordinaire.

Pour les commandes : `SimulationRunner.orders` donne `phase`, `time_left`, `offer_id`, `item`, `amount`, `get_progress()`, `get_reward()`,
`get_text()`. Pour les améliorations du noyau : `SimulationRunner.upgrades` donne `get_offered()`, `owned` et `check_purchase()`.

Pour le tableau de production : `SimulationRunner.stats` donne `get_produced()`, `get_delivered()` (dernière minute), `get_usage()` et
`find_cause()`. Pour les défis : `SimulationRunner.challenges` donne `get_open()`, `done` et `find()` (null dans la salle d'essai).

Pour la milice : `SimulationRunner.militia` donne `is_present()`, `phase`, `warning_left`, `squad` (`Militiaman` : `state`, `building` visé,
`work_left`), `is_armed(pylône)`, `pylon_range` et `get_shift_left()`. Exemple : `gameplay/proto/proto_militia_view.gd`.
Sa maison est un bâtiment `hall`. `building.type.human_only` : machine qu'aucun robot ne peut tenir.

Pour l'offensive : `SimulationRunner.offensive` (`phase`, `warning_left`, `get_wave_size()`, `repelled`). Les assaillants sont dans `militia.squad`,
avec `is_outsider` et `aims_core`.

Pour les fins : `story.is_choosing()`, `story.choices` (`StoryChoice`), `story.is_available(choix)`, `story.choose(id)` et `story.reconsider()`.
Illustrations attendues dans `assets/illustrations/fins/` : `final_domination`, `final_coexistence`, `final_collapse`, `final_door`.

Une partie reprise peut contenir d'emblée des épaves, des câbles coupés, des visiteurs ou un noyau arrêté : une vue lit l'état
dans son `setup()`, elle n'attend pas un signal. On ne change de partie (`start_new`, `start_saved`, `start_sandbox`) que depuis
l'écran de départ, quand aucune vue n'existe. Une nouvelle donnée de simulation s'ajoute à `save_state()`, `load_state()` et au
`SAVE_SCHEMA` de son système.

Pour l'écran titre : `SimulationRunner.get_saved_chapter()` donne le chapitre de la partie enregistrée sans l'ouvrir (1 sans sauvegarde).
`TitleCorridor.new(chapitre)` est un décor complet (caméra, lumières, ciel) à ajouter derrière une interface.
