extends Node
## Bus de signaux entre la simulation (rôle A, qui émet) et les visuels (rôle B, qui réagit).
## Contrat : docs/interfaces.md. Toute modification ici se fait aussi là-bas, dans la même PR.

# Les signaux sont émis depuis d'autres scripts : Godot les croit inutilisés.
@warning_ignore_start("unused_signal")

# Construction
signal building_placed(id: int, type: StringName, cell: Vector2i, rotation_steps: int)
signal building_removed(id: int, cause: StringName)
signal building_rotated(id: int, rotation_steps: int)
signal operator_changed(id: int, operator: StringName)
signal build_preview_changed(type: StringName, cell: Vector2i, state: StringName)

# Production et réseau
signal machine_state_changed(id: int, state: StringName)
signal flow_updated(segment_id: int, items_per_second: float, item_count: int)
signal network_link_added(link_id: int, from_id: int, to_id: int)
signal network_link_removed(link_id: int)
signal network_energy_changed(produced: int, used: int)
signal core_state_changed(enabled: bool)
signal network_link_changed(link_id: int, state: StringName)
signal zone_power_changed(zone: StringName, powered: bool)
signal delivery_completed(point_id: int, resource: StringName, amount: int)

# Logique de réseau
signal gate_state_changed(id: int, state: StringName)
## Règle de tri d'un côté : une ressource, JunctionRules.REST ou JunctionRules.CLOSED.
signal sort_rule_changed(id: int, side: int, rule: StringName)
signal logic_signal_changed(source_id: int, active: bool)
signal logic_wire_changed(gate_id: int, source_id: int)
signal logic_setting_changed(id: int, value: int)

# Humains et méfiance (scope : identifiant du village, ou &"global")
signal mistrust_changed(scope: StringName, old_value: float, new_value: float)
signal mistrust_threshold_crossed(threshold: float, rising: bool)
signal human_action_started(type: StringName, cell: Vector2i)
signal human_state_changed(id: int, state: StringName)

# Transport (cartes qui ont des routes)
## État : Truck.LOADING, LOADED, UNLOADING ou RETURNING.
signal truck_state_changed(line_id: int, truck_id: int, state: StringName)
## Ligne ouverte, fermée, ou nombre de camions changé.
signal transport_line_changed(line_id: int)
## La voie ferrée abandonnée vient d'être remise en état.
signal rail_restored
## Un camion vient de tomber en panne, ou d'être réparé.
signal truck_broken_changed(line_id: int, truck_id: int, is_broken: bool)
## Un barrage ferme cette cellule de route, ou la rouvre.
signal road_blocked_changed(cell: Vector2i, is_blocked: bool)
## Résultat : RoadblockSystem.LEFT, PAID, FORCED AVOIDED (les pylônes gardaient toute la route) ou CROWDED (trop de camions).
signal roadblock_ended(result: StringName)
## Une cellule de veine ne donne plus que son reste.
signal deposit_depleted(cell: Vector2i)

# Narration
signal house_state_changed(id: int, state: StringName)
## Une famille d'artisans quitte sa maison (`is_leaving`), ou y revient.
signal family_moved(house_id: int, is_leaving: bool)
signal house_outage_blamed(id: int)
signal union_phase_changed(phase: StringName)
signal union_agreement_changed(is_signed: bool)
## Phase : InspectionSystem.REST ou NOTICE. Résultat : PASSED, FAILED, FORGED ou EXPOSED.
signal inspection_phase_changed(phase: StringName)
signal inspection_ended(criterion: StringName, result: StringName)
signal militia_phase_changed(phase: StringName)
signal militia_shift_ended(was_assault: bool)
signal pylon_fired(pylon_id: int, human_id: int)
signal offensive_phase_changed(phase: StringName)
signal offensive_wave_ended(was_repelled: bool)
signal order_phase_changed(phase: StringName)
signal order_finished(order_id: StringName, was_kept: bool)
## Une étape d'un grand chantier est finie. `stage` : nombre d'étapes finies.
signal work_stage_finished(building_id: int, stage: int, is_done: bool)
signal upgrade_bought(upgrade_id: StringName)
signal challenge_completed(challenge_id: StringName)
signal objective_completed(id: StringName)
## Une question de l'histoire attend une réponse. Rien ne presse.
signal dilemma_offered(id: StringName)
## Le joueur a répondu : identifiants de la question et de la réponse.
signal dilemma_answered(id: StringName, option: StringName)
## Le réseau atteint un journal : le joueur peut l'ouvrir.
signal journal_reached(id: StringName)
signal story_entry_unlocked(entry_id: StringName, type: StringName)
signal act_changed(act: int)

@warning_ignore_restore("unused_signal")
