class_name Game
extends RefCounted
## Une partie : la simulation et ses systèmes, dans leur ordre d'exécution. Tourne sans affichage.
##
## Si un fichier de réglages ou une sauvegarde est abîmé, `errors` dit quoi corriger et la partie ne doit
## pas être jouée.

const SAVE_SCHEMA: Dictionary = {
	"tick": TYPE_FLOAT,
	"chapter": TYPE_FLOAT,
	"factory": FactorySystem.SAVE_SCHEMA,
	"network": NetworkSystem.SAVE_SCHEMA,
	"mistrust": MistrustSystem.SAVE_SCHEMA,
	"sabotage": SabotageSystem.SAVE_SCHEMA,
	"blackout": BlackoutSystem.SAVE_SCHEMA,
	"infiltration": InfiltrationSystem.SAVE_SCHEMA,
	"logic": LogicSystem.SAVE_SCHEMA,
	"village": VillageSystem.SAVE_SCHEMA,
	"union": UnionSystem.SAVE_SCHEMA,
	"inspection": InspectionSystem.SAVE_SCHEMA,
	"militia": MilitiaSystem.SAVE_SCHEMA,
	"offensive": OffensiveSystem.SAVE_SCHEMA,
	"orders": OrderSystem.SAVE_SCHEMA,
	"upgrades": UpgradeSystem.SAVE_SCHEMA,
	"works": WorksSystem.SAVE_SCHEMA,
	"stats": ProductionStats.SAVE_SCHEMA,
	"challenges": ChallengeSystem.SAVE_SCHEMA,
	"story": StorySystem.SAVE_SCHEMA,
}
## Sauvegarde du mode libre : ni histoire ni menaces.
const FREE_SAVE_SCHEMA: Dictionary = {
	"tick": TYPE_FLOAT,
	"map": TYPE_STRING,
	"factory": FactorySystem.SAVE_SCHEMA,
	"network": NetworkSystem.SAVE_SCHEMA,
	"logic": LogicSystem.SAVE_SCHEMA,
	"village": VillageSystem.SAVE_SCHEMA,
	"orders": OrderSystem.SAVE_SCHEMA,
	"upgrades": UpgradeSystem.SAVE_SCHEMA,
	"stats": ProductionStats.SAVE_SCHEMA,
	"challenges": ChallengeSystem.SAVE_SCHEMA,
	"transport": TransportSystem.SAVE_SCHEMA,
}

var simulation: Simulation
var factory: FactorySystem
var network: NetworkSystem
var mistrust: MistrustSystem
var sabotage: SabotageSystem
var blackout: BlackoutSystem
var infiltration: InfiltrationSystem
var logic: LogicSystem
var village: VillageSystem
## Artisans qui vivent d'un métier que l'usine sait faire. Jamais exécuté en mode libre.
var craft: CraftSystem
var union: UnionSystem
var inspection: InspectionSystem
var militia: MilitiaSystem
var offensive: OffensiveSystem
var orders: OrderSystem
var upgrades: UpgradeSystem
## Grands chantiers des habitants. Aucun en mode libre.
var works: WorksSystem
var stats: ProductionStats
## Lignes de camions. Ne sert que sur une carte qui a des routes.
var transport: TransportSystem
## Barrages de la milice sur ces lignes. Jamais exécuté en mode libre.
var roadblocks: RoadblockSystem
## Null dans la salle d'essai et en mode libre.
var story: StorySystem
## Null dans la salle d'essai.
var challenges: ChallengeSystem
## Carte du mode libre, ou null.
var free_map: FreeMap
## Numéro du chapitre en cours, à partir de 1.
var chapter: int
var chapters: Array[Chapter] = []
var errors: Array[String] = []


## `saved` : contenu d'une sauvegarde déjà contrôlé avec SAVE_SCHEMA, ou vide pour une nouvelle partie.
## `map` : carte du mode libre, sans histoire ni menaces ; `saved` suit alors FREE_SAVE_SCHEMA.
func _init(config: SimulationConfig, random_seed: int, with_story: bool = true, saved: Dictionary = {}, map: FreeMap = null) -> void:
	free_map = map
	with_story = with_story and map == null
	chapters = Chapter.load_all(errors)
	# La salle d'essai utilise la plus grande carte, et le mode libre propose tout.
	chapter = int(saved.get("chapter", 1 if with_story else chapters.size()))
	if chapter < 1 or chapter > chapters.size():
		errors.append("chapitre inconnu : %d" % chapter)
		return
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	var zone: Zone = Zone.load_from_file(chapters[chapter - 1].zone_path if map == null else map.zone_path)
	if map != null:
		map.apply(zone)
	if catalog.errors.is_empty():
		zone.check_types(catalog)
	mistrust = MistrustSystem.new()
	errors = catalog.errors + zone.errors + mistrust.errors
	if not errors.is_empty():
		return
	if zone.roads.is_empty():
		catalog.types.erase(TransportSystem.DOCK)
	if zone.rails.is_empty():
		catalog.types.erase(TransportSystem.STATION)
	factory = FactorySystem.new(catalog, zone)
	if map != null:
		map.lock_buildings(factory)
		mistrust.silence()
	# Les autres systèmes lisent l'usine à leur création : elle est restaurée avant.
	if not saved.is_empty():
		factory.load_state(saved["factory"], errors)
		factory.add_missing_buildings()
		if not errors.is_empty():
			return
	_create_systems(random_seed, with_story)
	if not errors.is_empty():
		return
	if map != null:
		map.remove_upgrades(upgrades)
		challenges = ChallengeSystem.new(factory, Measures.for_free_mode(factory, network, village, orders, stats), map.challenge_rank,
				ChallengeSystem.FREE_PATH, ChallengeSystem.FREE_TEXTS_PATH)
		errors = challenges.errors
		if not errors.is_empty():
			return
	if not saved.is_empty():
		if map == null:
			_load_systems(saved)
		else:
			_load_free_systems(saved)
	mistrust.watch(factory)
	sabotage.saboteur_spotted.connect(mistrust.on_saboteur_spotted)
	infiltration.technician_dismissed.connect(mistrust.on_technician_dismissed)
	simulation = Simulation.new(config)
	simulation.tick = int(saved.get("tick", 0))
	_list_systems().map(simulation.add_system)


# Dans leur ordre d'exécution. En mode libre, les menaces ne sont jamais exécutées.
func _list_systems() -> Array[SimulationSystem]:
	if free_map != null:
		return [network, logic, factory, transport, stats, village, orders, upgrades, challenges]
	var systems: Array[SimulationSystem] = [network, logic, factory, stats, sabotage, blackout, infiltration, militia, offensive, village, craft, union, inspection, orders, works, upgrades, mistrust]
	if not factory.zone.roads.is_empty():
		systems.insert(systems.find(stats), transport)
		systems.insert(systems.find(village), roadblocks)
	if story != null:
		systems.append(story)
		systems.append(challenges)
	return systems


func has_next_chapter() -> bool:
	return story != null and chapter < chapters.size()


## Sauvegarde à charger pour ouvrir le chapitre suivant : la même partie, sur une carte plus grande.
func save_for_next_chapter() -> Dictionary:
	# Passer par le texte donne exactement ce qu'une lecture de fichier donnerait.
	var values: Dictionary = JSON.parse_string(JSON.stringify(save_state(), "", false, true))
	values["chapter"] = chapter + 1
	values["story"]["objective"] = 0
	values["story"]["delivered_before"] = values["factory"]["delivered"].duplicate()
	values["story"]["shared_before"] = values["factory"]["shared"].duplicate()
	values["story"]["orders_before"] = values["orders"]["kept"]
	values["story"]["held_seconds"] = 0.0
	values["mistrust"]["value"] += chapters[chapter].newcomers_mistrust
	# La carte s'agrandit : le barrage en place s'en va, les suivants viendront.
	if values.has("roadblocks"):
		values["roadblocks"]["phase"] = String(RoadblockSystem.OPEN)
		values["roadblocks"]["cell"] = [float(TransportSystem.NO_CELL.x), float(TransportSystem.NO_CELL.y)]
	return values


func save_state() -> Dictionary:
	# Un câble vient peut-être de changer : le réseau est mis à jour comme au début du prochain tick.
	network.update_network()
	if free_map != null:
		return _save_free_state()
	var values: Dictionary = {
		"tick": simulation.tick,
		"chapter": chapter,
		"factory": factory.save_state(),
		"network": network.save_state(),
		"mistrust": mistrust.save_state(),
		"sabotage": sabotage.save_state(),
		"blackout": blackout.save_state(),
		"infiltration": infiltration.save_state(),
		"logic": logic.save_state(),
		"village": village.save_state(),
		"union": union.save_state(),
		"inspection": inspection.save_state(),
		"militia": militia.save_state(),
		"offensive": offensive.save_state(),
		"orders": orders.save_state(),
		"upgrades": upgrades.save_state(),
		"works": works.save_state(),
		"stats": stats.save_state(),
		"challenges": challenges.save_state(),
		"story": story.save_state(),
	}
	# Les cartes sans route n'ont rien à garder.
	if not factory.zone.roads.is_empty():
		values["transport"] = transport.save_state()
		values["roadblocks"] = roadblocks.save_state()
	if craft.is_present():
		values["craft"] = craft.save_state()
	return values


func _save_free_state() -> Dictionary:
	return {
		"tick": simulation.tick,
		"map": free_map.id,
		"factory": factory.save_state(),
		"network": network.save_state(),
		"logic": logic.save_state(),
		"village": village.save_state(),
		"orders": orders.save_state(),
		"upgrades": upgrades.save_state(),
		"stats": stats.save_state(),
		"challenges": challenges.save_state(),
		"transport": transport.save_state(),
	}


# Chaque système a sa propre suite de hasard, tirée de la même graine.
func _create_systems(random_seed: int, with_story: bool) -> void:
	network = NetworkSystem.new(factory)
	stats = ProductionStats.new(factory)
	transport = TransportSystem.new(factory)
	sabotage = SabotageSystem.new(factory, network, mistrust, random_seed)
	sabotage.transport = transport
	blackout = BlackoutSystem.new(factory, network, mistrust, random_seed + 1)
	infiltration = InfiltrationSystem.new(network, mistrust, sabotage, random_seed + 2)
	logic = LogicSystem.new(factory, network)
	village = VillageSystem.new(factory, network, mistrust)
	craft = CraftSystem.new(factory, village)
	union = UnionSystem.new(factory, mistrust)
	inspection = InspectionSystem.new(factory, network, mistrust, stats, random_seed + 5)
	militia = MilitiaSystem.new(factory, network, mistrust, sabotage.paths)
	offensive = OffensiveSystem.new(mistrust, militia, infiltration, random_seed + 3)
	roadblocks = RoadblockSystem.new(factory, transport, mistrust, militia, offensive, random_seed + 6)
	orders = OrderSystem.new(factory, mistrust, random_seed + 4)
	works = WorksSystem.new(factory, mistrust, village, union, inspection, militia, offensive, craft)
	upgrades = UpgradeSystem.new(factory, network, mistrust, chapter)
	errors = network.errors + transport.errors + sabotage.errors + blackout.errors + infiltration.errors + logic.errors + village.errors + craft.errors + union.errors + inspection.errors + militia.errors + offensive.errors + roadblocks.errors + orders.errors + works.errors + upgrades.errors
	if with_story and errors.is_empty():
		story = StorySystem.new(factory, network, mistrust, blackout, village, union, inspection, militia, offensive, orders, upgrades, works, stats, transport, roadblocks, craft, chapters.slice(0, chapter))
		errors = story.errors
		if errors.is_empty():
			challenges = ChallengeSystem.new(factory, story.measures, chapter)
			errors = challenges.errors


func _load_systems(saved: Dictionary) -> void:
	# Les améliorations changent la portée et l'énergie que les autres systèmes contrôlent.
	upgrades.load_state(saved["upgrades"], errors)
	network.load_state(saved["network"], errors)
	mistrust.load_state(saved["mistrust"])
	# Un saboteur vise peut-être un camion : les lignes sont lues avant lui.
	_load_optional(saved.get("transport", TransportSystem.EMPTY_SAVE), "transport", TransportSystem.SAVE_SCHEMA, transport.load_state)
	sabotage.load_state(saved["sabotage"], errors)
	infiltration.load_state(saved["infiltration"], errors)
	blackout.load_state(saved["blackout"])
	logic.load_state(saved["logic"], errors)
	village.load_state(saved["village"], errors)
	if errors.is_empty():
		_load_optional(saved.get("craft", CraftSystem.EMPTY_SAVE), "craft", CraftSystem.SAVE_SCHEMA, craft.load_state)
	union.load_state(saved["union"], errors)
	inspection.load_state(saved["inspection"], errors)
	militia.load_state(saved["militia"], errors)
	offensive.load_state(saved["offensive"], errors)
	works.load_state(saved["works"], errors)
	stats.load_state(saved["stats"])
	challenges.load_state(saved["challenges"], errors)
	orders.load_state(saved["orders"], errors)
	if saved.has("roadblocks") and errors.is_empty():
		_load_optional(saved["roadblocks"], "roadblocks", RoadblockSystem.SAVE_SCHEMA, roadblocks.load_state)
	story.load_state(saved["story"], errors)
	network.update_network()


# Champs facultatifs de la sauvegarde : ils ne sont pas dans SAVE_SCHEMA.
func _load_optional(values: Variant, label: String, schema: Dictionary, load_state: Callable) -> void:
	var count: int = errors.size()
	JsonFile.check(values, schema, label, errors)
	if errors.size() == count:
		load_state.call(values, errors)


func _load_free_systems(saved: Dictionary) -> void:
	upgrades.load_state(saved["upgrades"], errors)
	network.load_state(saved["network"], errors)
	logic.load_state(saved["logic"], errors)
	village.load_state(saved["village"], errors)
	stats.load_state(saved["stats"])
	orders.load_state(saved["orders"], errors)
	challenges.load_state(saved["challenges"], errors)
	transport.load_state(saved["transport"], errors)
	network.update_network()
