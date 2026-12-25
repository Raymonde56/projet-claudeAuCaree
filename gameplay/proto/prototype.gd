extends Node3D
## Salle grise jouable du jalon J1 : relie la souris et le clavier à la simulation.
## Lancer avec « -- --demo » pour démarrer avec une chaîne déjà construite.

## Outil de câblage : clic sur deux bâtiments pour les relier, sur un câble coupé pour le réparer.
const CABLE: StringName = &"cable"
## Une même touche passe d'un aiguillage à l'autre.
const SWITCH_ACTION: StringName = &"build_switch"
const BUILD_ACTIONS: Dictionary[StringName, StringName] = {
	&"extractor": &"build_extractor",
	&"smelter": &"build_smelter",
	&"conveyor": &"build_conveyor",
	&"relay": &"build_relay",
	&"mast": &"build_mast",
	&"generator": &"build_generator",
	CABLE: &"build_cable",
	&"floodlight": &"build_floodlight",
	&"counter": &"build_counter",
	&"timer": &"build_timer",
	&"gate": &"build_gate",
	&"merger_2": SWITCH_ACTION,
	&"drill": &"build_drill",
	&"assembler": &"build_assembler",
	&"workshop": &"build_workshop",
	&"pylon": &"build_pylon",
	TransportSystem.DOCK: &"build_dock",
	RadialMenu.DEMOLISH: RadialMenu.DEMOLISH,
}
const THRESHOLD_MESSAGES: Dictionary[int, String] = {
	20: "Les habitants commencent à parler de moi.",
	60: "Des techniciens veulent m'inspecter.",
	85: "Les habitants s'organisent contre moi.",
}
const STATE_NAMES: Dictionary[StringName, String] = {
	&"idle": "en attente",
	&"running": "en marche",
	&"slowed": "ralentie",
	&"unlinked": "à l'arrêt",
	&"broken": "détruite",
}
const DECISION_HINT: String = "Mon noyau   Clic : descendre au niveau zéro et choisir ma fin"
const REFUSED_HINT: String = "   n'entre pas : il faut un fusionneur (%s)"
const REFUSED_MESSAGE: String = "Deux tapis ne se rejoignent pas seuls : il faut un fusionneur (%s)."
const UNARMED_HINT: String = "désarmé : il lui faut mon noyau et assez d'énergie"
const HOUSE_STATE_NAMES: Dictionary[StringName, String] = {
	&"waiting": "pas encore éclairée par mon réseau : il faut un relais à portée",
	&"served": "éclairée, ses habitants se calment",
	&"outage": "en panne : réparer le câble ou produire plus d'énergie",
	&"empty": "vide : ses verriers sont partis, faute de travail. Un four confié à un verrier en fait revenir",
}
const AGREEMENT_HINTS: Dictionary[StringName, String] = {
	UnionSystem.VALID: "Clic : signer l'accord et garder au moins %d ouvriers",
	UnionSystem.SIGNED: "Accord signé : garder au moins %d ouvriers",
	UnionSystem.TOO_FEW_WORKERS: "Il veut au moins %d machines tenues par des ouvriers",
	UnionSystem.DISTRUST: "L'accord de %d ouvriers a été rompu : le syndicat refuse de parler pour le moment",
}
const OFFICE_HINTS: Dictionary[StringName, String] = {
	InspectionSystem.VALID: "Clic : falsifier le rapport (la trace restera)",
	InspectionSystem.NOT_NOW: "aucun contrôle annoncé pour le moment",
	InspectionSystem.NOTHING_TO_HIDE: "je suis en règle, il n'y a rien à falsifier",
	InspectionSystem.ALREADY_FORGED: "rapport falsifié : tiendra-t-il jusqu'au prochain contrôle ?",
}
const INSPECTION_MESSAGES: Dictionary[StringName, String] = {
	InspectionSystem.PASSED: "Contrôle réussi. Prime de %d crédits, confiance %d / %d.",
	InspectionSystem.FORGED: "Le faux rapport est passé. Prime de %d crédits, confiance %d / %d. Le prochain contrôle devra être bon.",
}
const ROADBLOCK_MESSAGES: Dictionary[StringName, String] = {
	RoadblockSystem.LEFT: "Le barrage est parti : la route est libre.",
	RoadblockSystem.PAID: "Passage payé : la route est libre. La prochaine fois, ils demanderont plus.",
	RoadblockSystem.FORCED: "Barrage forcé. La méfiance augmente, en partie pour toujours.",
	RoadblockSystem.AVOIDED: "Mes pylônes gardent toute la route : personne n'est venu la barrer.",
	RoadblockSystem.CROWDED: "Trop de camions à la file : la milice n'a pas trouvé où barrer la route.",
}
const GATE_STATE_NAMES: Dictionary[StringName, String] = {
	&"open": "ouverte",
	&"closed": "fermée",
	&"diverted": "dévie à droite",
}
const ACTION_MESSAGES: Dictionary[StringName, String] = {
	SabotageSystem.CUT_ACTION: "Un habitant s'approche des câbles.",
	SabotageSystem.BREAK_ACTION: "Un habitant armé d'une masse entre chez moi.",
	OffensiveSystem.ACTION: "Des groupes arrivent de toutes les villes. Ils visent mon noyau.",
	MilitiaSystem.ACTION: "La milice se rassemble devant sa caserne.",
	InfiltrationSystem.ACTION: "Un technicien vient désactiver mon noyau. Un clic sur lui pour l'éconduire.",
}
const JOURNAL_REACHED_HINT: String = "Un vieux journal   Clic : le lire"
const JOURNAL_FAR_HINT: String = "Un vieux journal. Mon réseau ne va pas jusqu'à lui : il me faut un bâtiment relié plus près"
## Distance à laquelle un clic atteint un camion, en cellules.
const TRUCK_REACH: float = 0.75
## Distance à laquelle un clic atteint le technicien, en cellules.
const PERSON_REACH: float = 0.8
## Hauteur de vue d'un site entier, en mètres (cartes à routes).
const SITE_DISTANCE: float = 21.0
const NO_CELL: Vector2i = Vector2i(-1, -1)
## L'interface apparaît à la fin de l'arrivée, et en autant de secondes après une cinématique.
const INTERFACE_LEVEL: float = 0.25
const INTERFACE_SECONDS: float = 0.5

## Joue la cinématique d'ouverture du chapitre. À régler avant d'ajouter la scène (voir proto_chapter.gd).
var plays_intro: bool = false

@onready var _simulation: Simulation = SimulationRunner.simulation
@onready var _factory: FactorySystem = SimulationRunner.factory
@onready var _mistrust: MistrustSystem = SimulationRunner.mistrust
@onready var _network: NetworkSystem = SimulationRunner.network
@onready var _sabotage: SabotageSystem = SimulationRunner.sabotage
@onready var _blackout: BlackoutSystem = SimulationRunner.blackout
@onready var _infiltration: InfiltrationSystem = SimulationRunner.infiltration
@onready var _offensive: OffensiveSystem = SimulationRunner.offensive
@onready var _logic: LogicSystem = SimulationRunner.logic
@onready var _village: VillageSystem = SimulationRunner.village
@onready var _union: UnionSystem = SimulationRunner.union
@onready var _inspection: InspectionSystem = SimulationRunner.inspection
@onready var _orders: OrderSystem = SimulationRunner.orders
@onready var _transport: TransportSystem = SimulationRunner.transport
@onready var _roadblocks: RoadblockSystem = SimulationRunner.roadblocks
@onready var _upgrades: UpgradeSystem = SimulationRunner.upgrades
@onready var _militia: MilitiaSystem = SimulationRunner.militia
## Null dans la salle d'essai et en mode libre.
@onready var _story: StorySystem = SimulationRunner.story
var _tool: StringName = &""
var _rotation: int = 0
var _last_drag_cell: Vector2i = NO_CELL
var _speed_before_pause: float = 1.0
var _cable_start: Building = null
# Fenêtre des lignes de camions, ou null sur une carte sans route.
var _transport_panel: ProtoTransportView = null
# Feuille de la région, ou null quand la carte tient en un seul lieu.
var _region: RegionView = null
var _roadblock_view: Node3D = preload("res://gameplay/proto/proto_roadblock_view.gd").new()
var _sounds: WorldSounds = WorldSounds.new()
var _demolisher: Demolisher = Demolisher.new()
var _advice: MachineAdvice
var _wrecks: WreckAdvice
# Cinématique en cours, ou null.
var _intro: ChapterIntro = null
# Vol de caméra à l'arrivée ou au départ, ou null.
var _flight: FactoryFlight = null

@onready var _view: MachinesView = $View
@onready var _conveyors: ConveyorsView = $Conveyors
@onready var _transport_view: TransportView = $TransportView
@onready var _network_view: NetworkView = $NetworkView
@onready var _humans_view: Node3D = $HumansView
@onready var _figures: FiguresView = $Figures
@onready var _militia_view: Node3D = $MilitiaView
@onready var _logic_view: Node3D = $LogicView
@onready var _village_view: VillageView = $VillageView
@onready var _works_view: WorksView = $WorksView
@onready var _district_view: Node3D = $DistrictView
@onready var _effects: ThreatEffects = $Effects
@onready var _camera: Node3D = $CameraPivot
@onready var _hud: GameHud = $Hud
@onready var _story_view: CanvasLayer = $StoryView
@onready var _journals_view: JournalsView = $JournalsView
@onready var _guide_view: Node3D = $GuideView
@onready var _production_view: CanvasLayer = $ProductionView
@onready var _sort_view: CanvasLayer = $SortView
@onready var _menu: CanvasLayer = $Menu


func _ready() -> void:
	if not SimulationRunner.is_ready():
		_hud.show_errors(SimulationRunner.errors)
		_story_view.set_process(false)
		set_process(false)
		set_process_unhandled_input(false)
		return
	var quality: SceneQuality = SceneQuality.new()
	add_child(quality)
	quality.setup($Sun, $WorldEnvironment)
	_view.setup(_factory, _network)
	_conveyors.setup(_factory, _view.control_map)
	_transport_view.setup(_factory, _transport, _view.control_map, _view.ground_material)
	add_child(_roadblock_view)
	_roadblock_view.setup(_roadblocks, _factory, _view.control_map)
	_humans_view.setup(_sabotage, _infiltration, _factory, _network)
	_figures.setup(_factory, _network, _sabotage, _infiltration)
	_militia_view.setup(_militia, _factory, _figures.operators)
	_network_view.setup(_factory, _network, _view.control_map)
	_logic_view.setup(_logic, _factory, _view.control_map)
	_district_view.setup(_blackout)
	_village_view.setup(_factory, _view, _village, _union, _militia, _inspection)
	_village_view.is_awaited = _figures.families.is_awaited
	_works_view.setup(SimulationRunner.works, _view)
	_hud.setup(_factory.catalog, BUILD_ACTIONS, _get_mode(), _mistrust)
	if SimulationRunner.has_map_changed:
		SimulationRunner.has_map_changed = false
		_hud.show_message.call_deferred("La région a changé : une carrière et une route séparent mon usine des villages. Tout ce qui était dehors est remboursé, et ce chapitre reprend à son début.")
	if _story != null:
		_journals_view.setup(_story, _factory, _view.control_map)
		_story_view.setup(_story, _menu, _factory, UiTexts.get_key(&"toggle_operator"))
		_story_view.journal_aimed.connect(func(cell: Vector2i) -> void: _camera.focus_on(Vector3(cell.x, 0.0, cell.y)))
		Events.objective_completed.connect(_on_objective_completed)
		Events.journal_reached.connect(func(_id: StringName) -> void: _hud.show_message("Un vieux journal est à ma portée. Quelqu'un l'a laissé sous une lanterne."))
		_guide_view.setup(BuildGuide.new(_story, _factory, _network), _view)
		_menu.guide_toggled.connect(_guide_view.set_enabled)
	else:
		_story_view.set_process(false)
	if SimulationRunner.challenges != null:
		Events.challenge_completed.connect(_on_challenge_completed)
	_production_view.setup(SimulationRunner.stats, _factory, SimulationRunner.challenges)
	_sort_view.setup(_factory, _camera)
	add_child(_demolisher)
	_demolisher.setup(_factory, _hud)
	_advice = MachineAdvice.new(_factory, SimulationRunner.stats)
	_wrecks = WreckAdvice.new(_factory, _network)
	_effects.lamp_level_changed.connect(_view.set_lamp_level)
	_effects.setup(_factory, _network, _sabotage, _blackout)
	_effects.machines.find_hit_point = _figures.visitors.get_hit_point
	_effects.machines.militia = _militia
	_effects.machines.transport = _transport
	_effects.machines.find_truck = _transport_view.get_truck_transform
	_figures.visitors.find_truck = _transport_view.get_truck_transform
	_effects.machines.find_militia_hit_point = _militia_view.get_hit_point
	add_child(_sounds)
	_sounds.setup(_camera, _transport_view.get_truck_transform)
	_effects.machines.struck.connect(func(place: Vector3) -> void: Sounds.play_at(&"coup_de_masse", place))
	_hud.tool_chosen.connect(_choose_tool)
	var zone_end: Vector2 = Vector2(_factory.zone.size - Vector2i.ONE)
	var start: Vector2 = _factory.zone.get_view_center()
	_camera.setup(Vector3(start.x, 0.0, start.y), Rect2(Vector2.ZERO, zone_end))
	if not _factory.zone.sites.is_empty():
		_add_transport_panel()
	if not _factory.zone.region.is_empty():
		_region = RegionView.new()
		add_child(_region)
		_region.setup(_factory, _network, _transport, _simulation, _camera)
		_region.place_camera(_region.map.plan.find_place_of_site(ProtoTransportView.FACTORY_SITE))
		_transport_panel.place_asked.disconnect(_camera.look_at_place.bind(SITE_DISTANCE))
		_transport_panel.site_asked.connect(func(site: int) -> void: _region.travel(_region.map.plan.find_place_of_site(site)))
	Events.mistrust_threshold_crossed.connect(_on_threshold_crossed)
	Events.human_action_started.connect(_on_human_action_started)
	Events.network_link_changed.connect(_on_link_changed)
	Events.machine_state_changed.connect(_on_machine_state_changed)
	Events.core_state_changed.connect(_on_core_state_changed)
	if not SimulationRunner.is_free():
		Events.house_outage_blamed.connect(func(_id: int) -> void: _hud.show_message("Une maison est restée dans le noir : le village m'en veut."))
	Events.union_agreement_changed.connect(_on_agreement_changed)
	Events.inspection_phase_changed.connect(_on_inspection_phase_changed)
	Events.inspection_ended.connect(_on_inspection_ended)
	Events.work_stage_finished.connect(_on_work_stage_finished)
	Events.deposit_depleted.connect(_on_deposit_depleted)
	Events.family_moved.connect(_on_family_moved)
	Events.order_phase_changed.connect(_on_order_phase_changed)
	Events.order_finished.connect(_on_order_finished)
	Events.militia_shift_ended.connect(_on_militia_shift_ended)
	Events.road_blocked_changed.connect(_on_road_blocked_changed)
	Events.roadblock_ended.connect(_on_roadblock_ended)
	Events.truck_broken_changed.connect(_on_truck_broken_changed)
	Events.offensive_wave_ended.connect(_on_wave_ended)
	_sabotage.saboteur_spotted.connect(_hud.show_message.bind("Un saboteur a fui la lumière. Il racontera ce qu'il a vu.", true))
	if "--demo" in OS.get_cmdline_user_args():
		_build_demo()
	_menu.leaving.connect(_start_flight.bind(true))
	if plays_intro:
		# La cinématique a son propre voile, déjà noir.
		SceneTransition.clear()
		_start_intro()
	elif SceneTransition.is_busy():
		_set_player_control(false, true)
		# Les cartes suivantes sont plus grandes que l'écran : on arrive au-dessus de l'usine, pas au milieu des quartiers.
		if SimulationRunner.get_chapter() > 1 and _factory.zone.sites.is_empty():
			_camera.setup(_get_factory_center(), Rect2(Vector2.ZERO, zone_end))
		_start_flight(false)
	SimulationRunner.running = true


func _add_transport_panel() -> void:
	_transport_panel = ProtoTransportView.new()
	add_child(_transport_panel)
	_transport_panel.setup(_factory, _network, _transport, _roadblocks, _story != null)
	_transport_panel.message_sent.connect(_hud.show_message)
	_transport_panel.place_asked.connect(_camera.look_at_place.bind(SITE_DISTANCE))
	# Dans l'histoire, la caméra part déjà de l'usine, à la distance où la cinématique la laisse.
	if _story == null:
		_camera.look_at_place(_transport_panel.get_site_center(ProtoTransportView.FACTORY_SITE), SITE_DISTANCE)


func _get_mode() -> GameHud.Mode:
	if _story != null:
		return GameHud.Mode.STORY
	return GameHud.Mode.FREE if SimulationRunner.is_free() else GameHud.Mode.SANDBOX


func _exit_tree() -> void:
	SimulationRunner.running = false


func _process(delta: float) -> void:
	# Un menu ouvert arrête aussi les effets.
	var shown_speed: float = _simulation.speed if SimulationRunner.running else 0.0
	_view.refresh((_simulation.tick + _simulation.get_interpolation()) * _simulation.tick_duration, delta)
	_conveyors.refresh(_simulation.tick, _simulation.get_interpolation())
	_transport_view.refresh(_simulation.get_interpolation(), (_simulation.tick + _simulation.get_interpolation()) * _simulation.tick_duration)
	if _transport_panel != null:
		_transport_view.show_selection(_transport_panel.selected)
		_transport_panel.refresh()
	_network_view.refresh(delta, shown_speed)
	_humans_view.refresh()
	_figures.refresh(_simulation)
	_militia_view.refresh(_simulation)
	_roadblock_view.refresh((_simulation.tick + _simulation.get_interpolation()) * _simulation.tick_duration)
	_logic_view.refresh()
	_district_view.refresh()
	_village_view.refresh(delta)
	_works_view.refresh(delta)
	if _story != null:
		_guide_view.refresh(delta, _get_mouse_cell() if _tool != &"" else NO_CELL)
		_story_view.refresh(_guide_view.text)
		_journals_view.refresh(delta)
	_effects.refresh(delta, shown_speed)
	_sounds.refresh(delta, shown_speed)
	_hud.show_energy(_network)
	_hud.show_wrecks(_wrecks.describe_crisis())
	_hud.show_village(_village)
	_hud.show_blackout(_blackout)
	_hud.show_union(_union)
	_hud.show_inspection(_inspection)
	_hud.show_orders(_orders)
	_hud.show_militia(_militia)
	_hud.show_roadblock(_roadblocks)
	_hud.show_offensive(_offensive, _militia)
	_hud.show_infiltration(_infiltration)
	_hud.show_status(_factory, _mistrust, _simulation.speed)
	if _flight != null:
		_follow_flight()
	if _intro != null or _flight != null:
		return
	if _region != null and _region.is_open():
		_hide_preview()
		_hud.show_hint("")
		return
	if _menu.is_open():
		_hud.close_build_menu()
	_update_cursor()
	var can_demolish: bool = _tool == RadialMenu.DEMOLISH and not _menu.is_open() and not _hud.is_build_menu_open()
	_demolisher.refresh(_get_mouse_cell(), delta, can_demolish)


# L'usine tourne pendant la cinématique, mais le joueur n'a pas la main : ni interface, ni messages, ni caméra.
# Les habitants attendent aussi : personne n'attaque quelqu'un qui ne peut pas répondre.
func _start_intro() -> void:
	var feel: CameraFeel = _camera.feel
	var plan: ChapterPlan = ChapterPlan.new(SimulationRunner.get_previous_zone(), _factory.zone,
			deg_to_rad(feel.start_pitch_degrees), feel.start_distance)
	_intro = ChapterIntro.new()
	add_child(_intro)
	_intro.setup(plan, _factory, _view, _camera.get_node("Camera"), $Sun, $WorldEnvironment,
			SimulationRunner.get_chapter(), SimulationRunner.get_chapter_title())
	_intro.finished.connect(_on_intro_finished)
	_set_player_control(false)


func _on_intro_finished() -> void:
	_intro = null
	_set_player_control(true)
	_show_interface(0.0)
	create_tween().tween_method(_show_interface, 0.0, 1.0, INTERFACE_SECONDS)


# La caméra suit le voile de SceneTransition : elle vient du loin, ou y retourne.
func _start_flight(is_leaving: bool) -> void:
	if _flight != null:
		_flight.finish()
	_flight = FactoryFlight.new()
	add_child(_flight)
	_flight.setup(_camera.get_node("Camera"), is_leaving)
	_camera.set_process(false)
	_view.hide_preview()


func _follow_flight() -> void:
	_flight.show_at(SceneTransition.level)
	var is_near: bool = SceneTransition.level < INTERFACE_LEVEL
	if is_near and not _hud.visible:
		_set_player_control(true)
		# Une touche déjà tenue ne doit pas déplacer la caméra du jeu avant la fin du vol.
		_camera.set_process(false)
	_show_interface(1.0 - SceneTransition.level / INTERFACE_LEVEL)
	if not SceneTransition.is_busy():
		_flight.finish()
		_flight = null
		_camera.set_process(true)


# Milieu des machines du joueur, ou du noyau tant qu'il n'en a aucune.
func _get_factory_center() -> Vector3:
	var cells: Array[Vector2i] = []
	for building: Building in _factory.buildings.values():
		if building.is_machine():
			cells.append(building.cell)
	if cells.is_empty():
		cells.append(_network.get_core().cell)
	var sum: Vector2 = Vector2.ZERO
	for cell: Vector2i in cells:
		sum += Vector2(cell)
	return Vector3(sum.x, 0.0, sum.y) / cells.size()


func _show_interface(opacity: float) -> void:
	for layer: CanvasLayer in [_hud, _story_view]:
		for child: Node in layer.get_children():
			if child is Control:
				(child as Control).modulate.a = clampf(opacity, 0.0, 1.0)


# `shows_people` : repères et habitants visibles, même sans la main.
func _set_player_control(enabled: bool, shows_people: bool = enabled) -> void:
	_hud.visible = enabled
	_story_view.set_shown(enabled)
	if _transport_panel != null:
		_transport_panel.is_shown = enabled
		_transport_panel.visible = _transport_panel.visible and enabled
	# Repères de jeu posés dans le décor : portée des projecteurs, compteurs.
	_humans_view.visible = shows_people
	_logic_view.visible = shows_people
	_guide_view.visible = shows_people
	_journals_view.visible = shows_people
	_figures.visitors.visible = shows_people
	_militia_view.visible = shows_people
	_roadblock_view.visible = shows_people
	var residents: Array[SimulationSystem] = [_sabotage, _blackout, _infiltration, _militia, _offensive, _roadblocks, _village, _union, _inspection, _orders]
	if enabled:
		residents.clear()
	_simulation.hold(residents)
	_camera.set_process(enabled)
	_camera.set_process_unhandled_input(enabled)


func _unhandled_input(event: InputEvent) -> void:
	if _intro != null or _flight != null:
		return
	if _menu.is_open():
		if event.is_action_pressed("cancel_tool"):
			_menu.close()
		return
	if _region != null and _use_region(event):
		return
	var cell: Vector2i = _get_mouse_cell()
	if event is InputEventMouseMotion:
		_drag(cell)
	elif event.is_action_pressed("build_place"):
		_last_drag_cell = cell
		if _use_roadblock(cell) or _repair_truck():
			return
		if _tool == RadialMenu.DEMOLISH:
			_demolisher.press(cell)
		elif not _dismiss_technician() and not _open_journal(cell) and not _open_decision(cell) and not _repair(cell) and not _sign_agreement(cell) \
				and not _forge_report(cell) and not _accept_order_at(cell) and not _open_upgrades(cell) and not _open_sorter(cell) and not _use_dock(cell):
			_build(cell)
	elif event.is_action_released("build_place"):
		_demolisher.release()
	elif event.is_action_pressed("build_remove"):
		_put_away()
	elif event.is_action_pressed(RadialMenu.DEMOLISH):
		_choose_tool(RadialMenu.DEMOLISH)
	elif event.is_action_pressed("switch_size"):
		_switch_size()
	elif event.is_action_pressed("build_rotate"):
		_rotate(cell)
	elif event.is_action_pressed("toggle_operator"):
		_toggle_operator(cell)
	elif event.is_action_pressed("accept_order"):
		_accept_order()
	elif event.is_action_pressed("toggle_production"):
		_production_view.toggle()
		_hud.close_help()
	elif event.is_action_pressed("other_order"):
		_orders.ask_another()
	elif event.is_action_pressed("camera_focus"):
		_focus_camera(cell)
	elif event.is_action_pressed("adjust_building"):
		_adjust(cell)
	elif event.is_action_pressed("toggle_network_view"):
		_network_view.toggle()
		_humans_view.show_network_colors(_network_view.enabled)
	elif event.is_action_pressed("build_menu"):
		_hud.open_build_menu()
	elif event.is_action_pressed("toggle_help"):
		_hud.toggle_help()
		_production_view.hide()
	elif event.is_action_pressed("open_memory"):
		if _story != null:
			_menu.open_memory()
	elif _get_mode() == GameHud.Mode.SANDBOX and _use_debug_key(event):
		return
	elif event.is_action_pressed("cancel_tool"):
		if _sort_view.visible:
			_sort_view.close()
		elif _tool == &"":
			_menu.open_pause()
		else:
			_choose_tool(&"")
	elif event.is_action_pressed("toggle_pause"):
		_toggle_pause()
	elif event.is_action_pressed("cycle_speed"):
		_cycle_speed()
	else:
		if event.is_action_pressed(SWITCH_ACTION) and _tool in RadialMenu.SWITCHES:
			_choose_next_switch()
			return
		for type_id: StringName in BUILD_ACTIONS:
			if event.is_action_pressed(BUILD_ACTIONS[type_id]):
				_choose_tool(type_id)


# Feuille de la région ouverte : elle garde toutes les commandes, sauf la pause et la vitesse.
func _use_region(event: InputEvent) -> bool:
	if event.is_action_pressed("open_region") or (_region.is_open() and event.is_action_pressed("cancel_tool")):
		_hud.close_build_menu()
		_region.toggle()
		return true
	return _region.is_open() and not event.is_action_pressed("toggle_pause") and not event.is_action_pressed("cycle_speed")


# Touches de la salle d'essai. Renvoie true si l'une d'elles a servi.
func _use_debug_key(event: InputEvent) -> bool:
	if event.is_action_pressed("debug_saboteur"):
		_call_saboteur(false)
	elif event.is_action_pressed("debug_destroyer"):
		_call_saboteur(true)
	elif event.is_action_pressed("debug_militia"):
		if not _militia.announce_assault():
			_hud.show_message("La milice est déjà en route.")
	elif event.is_action_pressed("debug_offensive"):
		_offensive.start()
	elif event.is_action_pressed("debug_technician"):
		if not _infiltration.send_technician():
			_hud.show_message("Un technicien est déjà passé par là.")
	elif event.is_action_pressed("debug_blackout"):
		if not _blackout.start_blackout():
			_hud.show_message("Aucun quartier à couper pour le moment.")
	else:
		return false
	return true


func _choose_tool(type_id: StringName) -> void:
	if _factory.locked.has(type_id):
		return
	_tool = &"" if type_id == _tool else type_id
	_cable_start = null
	if _transport_panel != null:
		_transport_panel.cancel()
	_sort_view.close()
	_hud.show_tool(_tool)


func _choose_next_switch() -> void:
	var switches: Array[StringName] = RadialMenu.SWITCHES.filter(
			func(type_id: StringName) -> bool: return not _factory.locked.has(type_id))
	if switches.size() > 1:
		_choose_tool(switches[(switches.find(_tool) + 1) % switches.size()])


# Double <-> triple : la pièce change sous le curseur, on garde sa direction.
func _switch_size() -> void:
	var other: StringName = _get_other_size(_tool)
	if other != &"":
		_choose_tool(other)


func _get_other_size(type_id: StringName) -> StringName:
	if type_id.ends_with(ToolBar.DOUBLE):
		return StringName(type_id.trim_suffix(ToolBar.DOUBLE) + ToolBar.TRIPLE)
	if type_id.ends_with(ToolBar.TRIPLE):
		return StringName(type_id.trim_suffix(ToolBar.TRIPLE) + ToolBar.DOUBLE)
	return &""


# Le clic droit ferme et range, il ne détruit aucun bâtiment. Avec l'outil câble, il retire le câble visé.
func _put_away() -> void:
	if _sort_view.visible:
		_sort_view.close()
	elif _transport_panel != null and _transport_panel.cancel():
		return
	elif _tool != CABLE or not _discard_cable():
		_choose_tool(&"")


func _get_mouse_cell() -> Vector2i:
	var point: Vector3 = _camera.get_ground_point()
	return Vector2i(roundi(point.x), roundi(point.z)) if point.is_finite() else NO_CELL


func _update_cursor() -> void:
	var cell: Vector2i = _get_mouse_cell()
	var building: Building = _factory.get_building_at(cell)
	_network_view.hide_guide()
	if _hud.is_build_menu_open():
		_hide_preview()
		_hud.show_hint("")
		return
	if _is_over_technician():
		_hide_preview()
		_hud.show_hint("Technicien   Clic : l'éconduire (la méfiance augmente)")
		return
	if _roadblocks.is_blocked() and _roadblocks.cell == cell:
		_hide_preview()
		_hud.show_hint(_describe_roadblock())
		return
	if _find_broken_truck() != null:
		_hide_preview()
		_hud.show_hint("Camion en panne   Clic : le réparer (%d crédits)" % _transport.get_repair_cost())
		return
	if _tool == RadialMenu.DEMOLISH:
		_hide_preview()
		_hud.show_hint(_guide_demolition(cell))
		return
	if _story != null and _story.reached_journals.values().has(cell):
		_hide_preview()
		_hud.show_hint(JOURNAL_REACHED_HINT)
		return
	if building != null and building.is_broken() and _cable_start == null:
		_hide_preview()
		_hud.show_hint(_wrecks.describe_wreck(building))
		return
	if _tool == CABLE:
		_hide_preview()
		_hud.show_hint(_guide_cable(building))
		return
	if _can_replace(cell):
		_view.show_preview(_tool, cell, building.rotation_steps, true)
		_hud.show_hint("Clic : remplacer par %s" % UiTexts.NAMES[_tool].to_lower())
		return
	if building != null:
		_hide_preview()
		_hud.show_hint(_transport_panel.describe(building) if building.is_dock() else _describe(building))
		return
	if _tool == &"" and _story != null and cell in _story.hidden_journals.values():
		_hide_preview()
		_hud.show_hint(JOURNAL_FAR_HINT)
		return
	if _tool == &"" or not _factory.zone.contains(cell):
		_hide_preview()
		_hud.show_hint("")
		return
	var state: StringName = _factory.check_placement(_tool, cell)
	_show_preview(cell, state == FactorySystem.VALID)
	var target: Building = _network.find_link_target(_tool, cell)
	var reach: float = _get_reach(_tool)
	_network_view.show_guide(_tool, cell, _rotation, target, reach)
	if state == FactorySystem.VALID and _network.is_node(_tool) and target == null:
		state = &"unlinked"
	_hud.show_hint(UiTexts.REASONS[state])


# Portée montrée pendant la pose : lumière, décharge ou câble.
func _get_reach(type_id: StringName) -> float:
	if type_id == SabotageSystem.FLOODLIGHT:
		return _sabotage.light_range
	if type_id == MilitiaSystem.PYLON:
		return _militia.pylon_range
	return _network.mast_span if type_id == NetworkSystem.MAST else _network.get_range(type_id)


func _show_preview(cell: Vector2i, is_valid: bool) -> void:
	_view.show_preview(_tool, cell, _factory.get_placed_rotation(_tool, cell, _rotation), is_valid)


func _hide_preview() -> void:
	_view.hide_preview()


func _describe_roadblock() -> String:
	if _tool == RadialMenu.DEMOLISH:
		return "Barrage   Clic : le forcer (méfiance +%d, en partie pour toujours)" % roundi(_roadblocks.get_forced_mistrust())
	var other: String = "%s : outil pour le forcer" % UiTexts.get_key(RadialMenu.DEMOLISH)
	if _roadblocks.phase == RoadblockSystem.WAVE:
		return "Barrage   Fermé jusqu'à la fin de la vague   %s" % other
	return "Barrage   Clic : payer le passage (%d crédits)   %s" % [_roadblocks.get_price(), other]


func _guide_demolition(cell: Vector2i) -> String:
	if not _demolisher.can_demolish(cell):
		return UiTexts.DESCRIPTIONS[RadialMenu.DEMOLISH]
	var building: Building = _factory.get_building_at(cell)
	var gain: String = "   +%d crédits" % _wrecks.get_salvage(building) if building.is_broken() else ""
	return "Clic maintenu : démonter   %s%s" % [UiTexts.NAMES[building.type.id], gain]


# Une maison ne dit combien de chemins l'éclairent que pendant l'objectif qui le demande.
func _describe_paths(house: Building) -> String:
	if _story == null or _story.get_objective() == null or _story.get_objective().goal != &"sheltered" or not _network.is_online(house):
		return ""
	return "   deux chemins jusqu'à moi" if _network.is_sheltered(house) else "   un seul chemin : un câble coupé peut l'éteindre"


func _describe(building: Building) -> String:
	var text: String = UiTexts.NAMES[building.type.id]
	if building.type.id == VillageSystem.HOUSE:
		return "%s   %s%s" % [text, HOUSE_STATE_NAMES[_village.get_house_state(building)], _describe_paths(building)]
	if building.type.id == VillageSystem.MARKET:
		if _orders.phase == OrderSystem.OFFERED:
			return "%s   Clic : accepter la commande « %s »" % [text, _orders.get_text(_orders.offer_id, "title")]
		return "%s   paie moitié prix, mais chaque livraison rassure les habitants%s" % [text, _describe_surplus(building)]
	if building.is_site():
		return "%s   %s" % [text, UiTexts.describe_work(SimulationRunner.works.works[building.type.id])]
	if building.type.kind == BuildingType.Kind.DELIVERY:
		return text + _describe_surplus(building)
	if building.type.id == UnionSystem.HALL:
		return "%s   %s" % [text, AGREEMENT_HINTS[_union.check_agreement()] % _union.quota]
	if building.type.id == InspectionSystem.OFFICE:
		return "%s   %s" % [text, OFFICE_HINTS[_inspection.check_forgery()]]
	if building.type.id == InspectionSystem.DAM:
		return "%s   %s" % [text, _describe_dam()]
	if building.type.id == NetworkSystem.CORE and _story != null and _story.is_choosing():
		return DECISION_HINT
	if building.type.id == NetworkSystem.CORE and _tool == &"" and _network.is_core_enabled() and not _upgrades.get_offered().is_empty():
		return "%s   Clic : améliorer" % text
	if building.type.id == MilitiaSystem.BARRACKS:
		return "%s   %d assauts, %d relèves calmes" % [text, _militia.assaults, _militia.quiet_shifts]
	if building.type.id == MilitiaSystem.PYLON:
		return "%s   %s" % [text, "prêt à tirer" if _militia.is_armed(building) else UNARMED_HINT]
	if _logic.is_logic(building):
		text += _describe_logic(building)
	if building.is_refused:
		text += REFUSED_HINT % UiTexts.get_key(SWITCH_ACTION)
	if building.is_sorter() and _tool in [&"", building.type.id]:
		text += "   Clic : régler le tri"
	if _network.is_node(building.type.id):
		text += "   %s" % _describe_link(building)
	if not building.is_machine():
		return text
	if _factory.zone.veins.has(building.cell):
		text += "   %s" % _describe_vein(building.cell)
	var robot: bool = building.operator == Building.ROBOT
	text += "   %s   %s" % ["Robot" if robot else "Ouvrier", STATE_NAMES[building.state]]
	if building.state == Building.SLOWED:
		text += " (%d %% de sa vitesse)" % roundi(building.network_speed * 100.0)
	for item: StringName in building.type.inputs:
		text += "   %s : %d / %d" % [UiTexts.NAMES[item], building.stock_in.get(item, 0), building.type.inputs[item]]
	if building.type.human_only:
		text += "   (aucun robot ne sait la tenir)"
	elif not robot:
		text += "   (robot : %d crédits)" % _factory.catalog.operator_costs[Building.ROBOT]
	if SimulationRunner.craft.is_present() and SimulationRunner.craft.is_giving_work(building):
		text += "   %s" % _describe_craft(robot)
	var advice: String = _advice.describe(building)
	return text if advice == "" else "%s\n%s" % [text, advice.left(1).to_upper() + advice.substr(1)]


# Un four compte pour les familles du village, dans un sens ou dans l'autre.
func _describe_craft(robot: bool) -> String:
	var craft: CraftSystem = SimulationRunner.craft
	var count: int = craft.count_families()
	var families: String = "%d %s sur %d" % [count, "famille" if count < 2 else "familles", craft.count_homes()]
	return "prive des familles de travail, reste %s" % families if robot else "%s : savoir-faire × %s" % [families, String.num(craft.get_skill(), 2).replace(".", ",")]


# Ressources livrées en trop en ce moment, donc payées bien moins cher.
func _describe_vein(cell: Vector2i) -> String:
	if _factory.is_vein_empty(cell):
		return "veine épuisée : %d %% du débit" % roundi(_factory.zone.vein_left_share * 100.0)
	return "veine : reste %d sur %d" % [_factory.get_vein_left(cell), _factory.zone.vein_amount]


func _describe_surplus(point: Building) -> String:
	var names: Array = _factory.accounts.get_full_items(point.id).map(func(item: StringName) -> String: return UiTexts.NAMES[item])
	return "" if names.is_empty() else "   Trop de livraisons, payées %d %% du prix : %s" % [roundi(_factory.catalog.surplus_share * 100.0), ", ".join(names)]


func _describe_dam() -> String:
	if not _inspection.is_active():
		return "à l'arrêt : la relier à mon noyau, un mât porte jusqu'ici"
	return "confiance des ingénieurs %d / %d   énergie +%d   machines +%d %%" % [
			_inspection.trust, _inspection.trust_maximum, _inspection.get_dam_energy(), roundi((_factory.tuning - 1.0) * 100.0)]


func _describe_link(building: Building) -> String:
	if building.type.id == NetworkSystem.CORE:
		if _network.is_core_enabled() and _factory.credits < _factory.catalog.salvage_below:
			return "en marche, récupère de la ferraille en attendant mieux"
		return "en marche" if _network.is_core_enabled() else "arrêté par un technicien"
	if _network.is_dark(building):
		return "quartier privé de courant"
	return "relié à mon noyau" if _network.is_online(building) else "non relié à mon noyau"


func _describe_logic(building: Building) -> String:
	if building.is_gate():
		var wired: bool = _logic.get_source(building) != null
		return "   %s   %s" % [GATE_STATE_NAMES[building.state], "reliée à un signal" if wired else "sans signal (outil câble pour la relier)"]
	var source: LogicSource = _logic.sources[building.id]
	var signal_text: String = "signal actif" if source.active else "pas de signal"
	var key: String = UiTexts.get_key(&"adjust_building")
	if source.is_counter():
		return "   %d / %d items devant lui   %s   (%s : changer le seuil)" % [_logic.get_count(source), source.get_setting(), signal_text, key]
	return "   change toutes les %d s   %s   (%s : changer la durée)" % [source.get_setting(), signal_text, key]


func _adjust(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	if building != null:
		_logic.cycle_setting(building)


func _is_over_technician() -> bool:
	var technician: Technician = _infiltration.technician
	if technician == null or technician.state == Technician.LEAVING:
		return false
	# Le noyau peut le cacher : pendant qu'il y travaille, viser le noyau suffit.
	if technician.state == Technician.DISABLING and _get_mouse_cell() == _network.get_core().cell:
		return true
	var point: Vector3 = _camera.get_ground_point()
	return point.is_finite() and Vector2(point.x, point.z).distance_to(technician.position) <= PERSON_REACH


# Renvoie true si le clic a servi à cela.
func _dismiss_technician() -> bool:
	if not _is_over_technician():
		return false
	_hud.show_message("Le technicien repart. Les habitants se demandent ce que je cache.")
	return _infiltration.dismiss_technician()


# Un clic sur une épave la répare, quel que soit l'outil. Renvoie true si le clic a servi à cela.
func _repair(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	if building == null or not building.is_broken() or _cable_start != null:
		return false
	if _factory.repair_building(building.id):
		_hud.show_message("%s : de nouveau en état." % UiTexts.NAMES[building.type.id])
	else:
		_hud.show_message("Réparer coûte %d crédits, démonter en rend %d." % [_factory.get_repair_cost(building), _wrecks.get_salvage(building)])
	return true


func _find_broken_truck() -> Truck:
	return _transport_view.find_broken_truck(_camera.get_ground_point(), TRUCK_REACH)


# Un clic sur un camion en panne le répare, quel que soit l'outil. Renvoie true si le clic a servi à cela.
func _repair_truck() -> bool:
	var truck: Truck = _find_broken_truck()
	if truck == null:
		return false
	if _transport.repair_truck(truck):
		_hud.show_message("Camion : de nouveau en route.")
	else:
		_hud.show_message("Réparer le camion coûte %d crédits." % _transport.get_repair_cost())
	return true


# Un clic sur un journal à portée l'ouvre, quel que soit l'outil. Renvoie true si le clic a servi à cela.
func _open_journal(cell: Vector2i) -> bool:
	if _story == null:
		return false
	var id: Variant = _story.reached_journals.find_key(cell)
	return id != null and _story.open_journal(id)


# À la fin de l'histoire, un clic sur le noyau ouvre le choix. Renvoie true si le clic a servi à cela.
func _open_decision(cell: Vector2i) -> bool:
	var core: Building = _network.get_core()
	if _story == null or not _story.is_choosing() or _tool == CABLE or core == null or core.cell != cell:
		return false
	_menu.open_decision()
	return true


# Un clic sur la maison du syndicat signe l'accord. Renvoie true si le clic a servi à cela.
func _sign_agreement(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	if building == null or building.type.id != UnionSystem.HALL or _tool == CABLE:
		return false
	if not _union.sign_agreement():
		_hud.show_message(AGREEMENT_HINTS[_union.check_agreement()] % _union.quota)
	return true


# Un clic sur le bureau d'études falsifie le rapport en cours. Renvoie true si le clic a servi à cela.
func _forge_report(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	if building == null or building.type.id != InspectionSystem.OFFICE or _tool == CABLE:
		return false
	if _inspection.forge_report():
		_hud.show_message("Rapport falsifié. Si le contrôle suivant échoue, les ingénieurs comprendront.", true)
	else:
		_hud.show_message("%s : %s." % [UiTexts.NAMES[InspectionSystem.OFFICE], OFFICE_HINTS[_inspection.check_forgery()]])
	return true


# Un clic sur un barrage paie le passage ; avec l'outil Démonter, il le force. Renvoie true si le clic a servi à cela.
func _use_roadblock(cell: Vector2i) -> bool:
	if not _roadblocks.is_blocked() or _roadblocks.cell != cell:
		return false
	if _tool == RadialMenu.DEMOLISH:
		_roadblocks.force()
	elif not _roadblocks.pay():
		_hud.show_message("Personne ne négocie pendant une vague." if _roadblocks.phase == RoadblockSystem.WAVE
				else "Pas assez de crédits : ils en demandent %d." % _roadblocks.get_price())
	return true


# Un clic sur un marché accepte la commande proposée. Renvoie true si le clic a servi à cela.
func _accept_order_at(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	if building == null or building.type.id != VillageSystem.MARKET or _tool == CABLE:
		return false
	return _accept_order()


func _accept_order() -> bool:
	if not _orders.accept():
		return false
	_hud.show_message("Commande acceptée : livrer %d × %s au marché." % [_orders.amount, UiTexts.NAMES[_orders.item]])
	return true


# Sans outil, un clic sur le noyau ouvre ses améliorations. Renvoie true si le clic a servi à cela.
func _open_upgrades(cell: Vector2i) -> bool:
	var core: Building = _network.get_core()
	if _tool != &"" or core == null or core.cell != cell or _upgrades.get_offered().is_empty():
		return false
	_menu.open_upgrades()
	return true


# Sans outil, ou avec le même trieur en main, un clic sur un trieur ouvre ses réglages. Renvoie true si le clic a servi à cela.
func _open_sorter(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	if building != null and _sort_view.is_editing(building):
		return true
	_sort_view.close()
	if building == null or not building.is_sorter() or not _tool in [&"", building.type.id]:
		return false
	_sort_view.open(building)
	return true


# Sans outil, ou un quai en main : les quais s'ouvrent en ligne et montrent la leur. Renvoie true si le clic a servi à cela.
func _use_dock(cell: Vector2i) -> bool:
	return _transport_panel != null and _tool in [&"", TransportSystem.DOCK, TransportSystem.STATION] and _transport_panel.click(_factory.get_building_at(cell))


func _build(cell: Vector2i) -> void:
	if _tool == CABLE:
		_use_cable(cell)
	elif _can_replace(cell):
		_replace_belt(cell)
	elif _tool != &"" and _factory.zone.contains(cell):
		if _factory.place(_tool, cell, _rotation) == null:
			Sounds.play(&"refus")
		_warn_if_refused(cell)


# Prévient quand le tapis posé ici ne livre pas, ou en prive un voisin.
func _warn_if_refused(cell: Vector2i) -> void:
	_factory.update_layout()
	for offset: Vector2i in [Vector2i.ZERO] + Building.DIRECTIONS:
		var building: Building = _factory.get_building_at(cell + offset)
		if building != null and building.is_refused:
			_hud.show_message(REFUSED_MESSAGE % UiTexts.get_key(SWITCH_ACTION))
			return


# Une porte ou un aiguillage se pose directement sur un convoyeur, ou sur la même pièce dans l'autre taille :
# il en prend la place et l'orientation.
func _can_replace(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	if building == null or not (_tool == &"gate" or _tool in RadialMenu.SWITCHES):
		return false
	if not building.is_belt() and building.type.id != _get_other_size(_tool):
		return false
	return _factory.catalog.types[_tool].cost <= _factory.credits + building.type.cost


func _replace_belt(cell: Vector2i) -> void:
	var replaced: Building = _factory.get_building_at(cell)
	_factory.remove(replaced.id)
	_factory.place(_tool, cell, replaced.rotation_steps)
	# Passer un trieur de double à triple garde ses réglages.
	var placed: Building = _factory.get_building_at(cell)
	for side: int in replaced.sort_rules:
		_factory.set_sort_rule(placed.id, side, replaced.sort_rules[side])
	_warn_if_refused(cell)


# Clic gauche maintenu : trace une ligne de convoyeurs qui suit la souris.
func _drag(cell: Vector2i) -> void:
	if _tool != &"conveyor" or not Input.is_action_pressed("build_place") or _last_drag_cell == NO_CELL:
		return
	while _last_drag_cell != cell:
		var step: Vector2i = _get_step(_last_drag_cell, cell)
		_rotation = Building.DIRECTIONS.find(step)
		var previous: Building = _factory.get_building_at(_last_drag_cell)
		if previous != null and previous.is_conveyor():
			_factory.rotate_building(previous.id, _rotation)
		_last_drag_cell += step
		_build(_last_drag_cell)


# Pas d'une cellule, en ligne droite, vers la cellule visée.
func _get_step(from: Vector2i, to: Vector2i) -> Vector2i:
	var offset: Vector2i = to - from
	return Vector2i(signi(offset.x), 0) if absi(offset.x) >= absi(offset.y) else Vector2i(0, signi(offset.y))


# Renvoie false si aucun câble n'est visé.
func _discard_cable() -> bool:
	var link: NetworkLink = _find_link_under_mouse()
	if link == null:
		return false
	if not _network.discard_link(link.id):
		_hud.show_message("Retirer un câble coupé coûte %d crédits." % _network.repair_cost)
	return true


func _rotate(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	if building != null:
		_factory.rotate_building(building.id, building.rotation_steps + 1)
	else:
		_rotation = (_rotation + 1) % Building.DIRECTIONS.size()


func _toggle_operator(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	if building == null or not building.is_machine() or building.is_broken():
		return
	var operator: StringName = Building.HUMAN if building.operator == Building.ROBOT else Building.ROBOT
	if building.type.human_only:
		_hud.show_message("Aucun robot ne sait tenir cette machine.")
	elif not _factory.set_operator(building.id, operator):
		_hud.show_message("Pas assez de crédits pour un robot.")


func _focus_camera(cell: Vector2i) -> void:
	if _factory.get_building_at(cell) != null:
		_camera.focus_on(Vector3(cell.x, 0.0, cell.y))


func _guide_cable(building: Building) -> String:
	if _cable_start != null and building != null and building != _cable_start:
		if _logic.check_wire(_cable_start, building) != LogicSystem.NOT_A_PAIR:
			return _guide_wire(building)
		var state: StringName = _network.check_link(_cable_start, building)
		if state == NetworkSystem.VALID:
			_network_view.show_guide(_cable_start.type.id, _cable_start.cell, _cable_start.rotation_steps, building, 0.0)
			return "Clic : tirer le câble"
		return UiTexts.REASONS[state]
	if _cable_start != null:
		_network_view.show_guide(_cable_start.type.id, _cable_start.cell, _cable_start.rotation_steps, null, _get_reach(_cable_start.type.id))
		return "Choisir le deuxième bâtiment"
	if building != null and _network.is_node(building.type.id):
		return "Clic : tirer un câble depuis ce bâtiment"
	if _is_over_cut_cable():
		return "Clic : réparer ce câble (%d crédits)" % _network.repair_cost
	return "Un clic sur deux bâtiments pour les relier. Clic droit sur un câble : le retirer."


func _guide_wire(building: Building) -> String:
	if _logic.check_wire(_cable_start, building) == LogicSystem.TOO_FAR:
		return UiTexts.REASONS[LogicSystem.TOO_FAR]
	_network_view.show_guide(_cable_start.type.id, _cable_start.cell, _cable_start.rotation_steps, building, 0.0)
	var gate: Building = building if building.is_gate() else _cable_start
	var source: LogicSource = _logic.get_source(gate)
	var is_wired: bool = source != null and source.building in [building, _cable_start]
	return "Clic : retirer le fil de signal" if is_wired else "Clic : relier la porte à ce signal"


func _use_cable(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	# Un convoyeur ne se câble pas, et une réparation passe avant une porte : le clic vise le câble au-dessus.
	if building != null and not _network.is_node(building.type.id):
		if not building.is_gate() or (_cable_start == null and _is_over_cut_cable()):
			building = null
	if building != null and _cable_start == null:
		_cable_start = building
	elif building != null:
		if _logic.check_wire(_cable_start, building) == LogicSystem.VALID:
			_logic.toggle_wire(_cable_start, building)
		else:
			_network.add_link(_cable_start, building)
		_cable_start = null
	else:
		_cable_start = null
		var link: NetworkLink = _find_link_under_mouse()
		if link != null:
			_network.repair_link(link.id)


func _is_over_cut_cable() -> bool:
	var link: NetworkLink = _find_link_under_mouse()
	return link != null and link.state == NetworkLink.CUT


func _call_saboteur(wants_machine: bool) -> void:
	if _sabotage.send_saboteur(wants_machine) == null:
		_hud.show_message("Rien à saboter.")


func _find_link_under_mouse() -> NetworkLink:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var mouse: Vector2 = get_viewport().get_mouse_position()
	return _network_view.find_link_on_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))


func _toggle_pause() -> void:
	if _simulation.speed > 0.0:
		_speed_before_pause = _simulation.speed
		_simulation.speed = 0.0
	else:
		_simulation.speed = _speed_before_pause


func _cycle_speed() -> void:
	var steps: Array[float] = SimulationRunner.config.speed_steps.filter(func(step: float) -> bool: return step > 0.0)
	if not steps.is_empty():
		_simulation.speed = steps[(steps.find(_simulation.speed) + 1) % steps.size()]


func _on_objective_completed(id: StringName) -> void:
	for objective: Objective in _story.objectives:
		if objective.id == id and not objective.unlocks.is_empty():
			var names: Array = objective.unlocks.map(func(type_id: StringName) -> String: return UiTexts.NAMES[type_id])
			_hud.show_message("Débloqué : %s." % ", ".join(names))


func _on_challenge_completed(id: StringName) -> void:
	var challenge: Challenge = SimulationRunner.challenges.find(id)
	_hud.show_message("Défi réussi : %s. Prime : %d crédits." % [challenge.title, challenge.reward])


func _on_threshold_crossed(threshold: float, rising: bool) -> void:
	if rising and THRESHOLD_MESSAGES.has(int(threshold)):
		_hud.show_message(THRESHOLD_MESSAGES[int(threshold)], true)


func _on_human_action_started(type: StringName, _cell: Vector2i) -> void:
	if ACTION_MESSAGES.has(type):
		_hud.show_message(ACTION_MESSAGES[type], true)


func _on_core_state_changed(enabled: bool) -> void:
	_hud.show_message("Mon noyau a redémarré." if enabled else "Le technicien a désactivé mon noyau : toute l'usine ralentit.", not enabled)


func _on_machine_state_changed(id: int, state: StringName) -> void:
	if state == Building.BROKEN:
		var building: Building = _factory.buildings[id]
		_hud.show_message("%s hors service après un sabotage. Un clic dessus pour réparer (%d crédits)." % [
				UiTexts.NAMES[building.type.id], _factory.get_repair_cost(building)], true)


func _on_truck_broken_changed(_line_id: int, _truck_id: int, is_broken: bool) -> void:
	if is_broken:
		_hud.show_message("Un camion arrêté a été saboté. Un clic dessus pour le réparer (%d crédits)." % _transport.get_repair_cost(), true)


func _on_agreement_changed(is_signed: bool) -> void:
	if is_signed:
		_hud.show_message("Accord signé : garder au moins %d ouvriers." % _union.quota)
	else:
		_hud.show_message("Accord rompu : la méfiance augmente, en partie pour toujours.", true)


func _on_inspection_phase_changed(phase: StringName) -> void:
	if phase == InspectionSystem.NOTICE:
		_hud.show_message("Les ingénieurs annoncent un contrôle. %s" % _inspection.get_text(_inspection.criterion, "request"))


func _on_inspection_ended(_criterion: StringName, result: StringName) -> void:
	if result == InspectionSystem.EXPOSED:
		_hud.show_message("Le faux rapport est découvert : les ingénieurs ne me croient plus.", true)
	elif result == InspectionSystem.FAILED:
		_hud.show_message("Contrôle manqué. Confiance %d / %d." % [_inspection.trust, _inspection.trust_maximum], true)
	else:
		_hud.show_message(INSPECTION_MESSAGES[result] % [_inspection.get_reward(), _inspection.trust, _inspection.trust_maximum])


func _on_order_phase_changed(phase: StringName) -> void:
	if phase == OrderSystem.OFFERED:
		_hud.show_message("Au marché : %s" % _orders.get_text(_orders.offer_id, "request"))


func _on_order_finished(order_id: StringName, was_kept: bool) -> void:
	_hud.show_message(_orders.get_text(order_id, "kept" if was_kept else "missed"), not was_kept)


func _on_militia_shift_ended(was_assault: bool) -> void:
	_hud.show_message("La milice est rentrée à la caserne." if was_assault else "Relève de la milice : rien à signaler.")


func _on_road_blocked_changed(cell: Vector2i, is_blocked: bool) -> void:
	if not is_blocked:
		return
	_hud.show_message("La route est barrée, côté « %s ». Les camions attendent devant." % _factory.zone.get_nearest_site_name(cell), true)


func _on_roadblock_ended(result: StringName) -> void:
	_hud.show_message(ROADBLOCK_MESSAGES[result], result == RoadblockSystem.FORCED)


func _on_wave_ended(was_repelled: bool) -> void:
	_hud.show_message("Vague repoussée : mon noyau a tenu." if was_repelled else "Mon noyau s'est arrêté : cette vague ne compte pas.", not was_repelled)


func _on_deposit_depleted(_cell: Vector2i) -> void:
	_hud.show_message("Une case de la vieille veine est épuisée : elle ne donne plus que %d %% de son métal. La carrière, elle, ne s'épuise pas." % roundi(_factory.zone.vein_left_share * 100.0))


func _on_family_moved(_house_id: int, is_leaving: bool) -> void:
	if is_leaving:
		_hud.show_message("Une famille de verriers s'en va par la route, sa maison est vide. Mes robots tiennent trop de fours.")
	else:
		_hud.show_message("Une famille de verriers revient par la route. Sa maison attend la lumière.")


func _on_work_stage_finished(building_id: int, stage: int, is_done: bool) -> void:
	var title: String = UiTexts.NAMES[_factory.buildings[building_id].type.id]
	if is_done:
		_hud.show_message("%s en service : %s" % [title, UiTexts.WORK_EFFECTS[_factory.buildings[building_id].type.id]])
	else:
		_hud.show_message("%s : étape %d finie. Le chantier attend d'autres ressources." % [title, stage])


func _on_link_changed(_id: int, state: StringName) -> void:
	if state == NetworkLink.CUT:
		_hud.show_message("Un câble a été coupé, ce qui en dépend s'arrête : le réparer avec l'outil câble (%d crédits)." % _network.repair_cost, true)


func _build_demo() -> void:
	_factory.credits += 1000
	_factory.place(&"relay", Vector2i(7, 2), 0)
	_factory.place(&"relay", Vector2i(6, 7), 0)
	_factory.place(&"extractor", Vector2i(3, 4), 0)
	_place_line(Vector2i(4, 4), 5, 0)
	_factory.place(&"smelter", Vector2i(9, 4), 0)
	_place_line(Vector2i(10, 4), 4, 0)
	_place_line(Vector2i(14, 4), 2, 1)
	_place_line(Vector2i(14, 6), 7, 0)
	_factory.place(&"extractor", Vector2i(3, 9), 0)
	_place_line(Vector2i(4, 9), 5, 0)
	_place_line(Vector2i(9, 9), 5, 3)
	_factory.place(&"floodlight", Vector2i(8, 6), 0)
	_factory.place(&"generator", Vector2i(8, 0), 0)
	# Quand la ligne du bas est pleine, la porte envoie le surplus de métal directement à la livraison.
	_factory.remove(_factory.get_building_at(Vector2i(6, 9)).id)
	_factory.place(&"counter", Vector2i(10, 7), 2)
	_factory.place(&"gate", Vector2i(6, 9), 0)
	_place_line(Vector2i(6, 10), 2, 1)
	_place_line(Vector2i(6, 12), 15, 0)
	_place_line(Vector2i(21, 12), 6, 3)
	for cell: Vector2i in [Vector2i(3, 9), Vector2i(3, 4)]:
		_factory.set_operator(_factory.get_building_at(cell).id, Building.ROBOT)


func _place_line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)
