extends Node
## Fait avancer la simulation à chaque image. Seul lien entre le moteur et la simulation.
##
## Si un fichier de réglages est abîmé, rien ne démarre et `errors` dit quoi corriger : une usine
## sans bâtiments ni recettes n'aurait pas de valeurs de secours sensées.

var config: SimulationConfig
var simulation: Simulation
var factory: FactorySystem
var network: NetworkSystem
var mistrust: MistrustSystem
var sabotage: SabotageSystem
var blackout: BlackoutSystem
var infiltration: InfiltrationSystem
var logic: LogicSystem
var errors: Array[String] = []


func _ready() -> void:
	config = SimulationConfig.load_from_file()
	for error: String in config.errors:
		push_error("Réglages de la simulation : %s" % error)
	errors = _start_game()
	for error: String in errors:
		push_error("Réglages du jeu : %s" % error)


func _process(delta: float) -> void:
	if is_ready():
		simulation.advance(delta)


func is_ready() -> bool:
	return simulation != null


func _start_game() -> Array[String]:
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	var zone: Zone = Zone.load_from_file()
	if catalog.errors.is_empty():
		zone.check_types(catalog)
	var new_mistrust: MistrustSystem = MistrustSystem.new()
	var found: Array[String] = catalog.errors + zone.errors + new_mistrust.errors
	if not found.is_empty():
		return found
	var new_factory: FactorySystem = FactorySystem.new(catalog, zone)
	var new_network: NetworkSystem = NetworkSystem.new(new_factory)
	var new_sabotage: SabotageSystem = SabotageSystem.new(new_factory, new_network, new_mistrust, randi())
	var new_blackout: BlackoutSystem = BlackoutSystem.new(new_factory, new_network, new_mistrust, randi())
	var new_infiltration: InfiltrationSystem = InfiltrationSystem.new(new_network, new_mistrust, new_sabotage, randi())
	var new_logic: LogicSystem = LogicSystem.new(new_factory, new_network)
	found = new_network.errors + new_sabotage.errors + new_blackout.errors + new_infiltration.errors + new_logic.errors
	if not found.is_empty():
		return found
	factory = new_factory
	network = new_network
	mistrust = new_mistrust
	mistrust.watch(factory)
	sabotage = new_sabotage
	blackout = new_blackout
	infiltration = new_infiltration
	infiltration.technician_dismissed.connect(mistrust.on_technician_dismissed)
	logic = new_logic
	sabotage.saboteur_spotted.connect(mistrust.on_saboteur_spotted)
	simulation = Simulation.new(config)
	simulation.add_system(network)
	simulation.add_system(logic)
	simulation.add_system(factory)
	simulation.add_system(sabotage)
	simulation.add_system(blackout)
	simulation.add_system(infiltration)
	simulation.add_system(mistrust)
	return found
