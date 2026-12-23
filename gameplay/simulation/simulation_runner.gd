extends Node
## Fait avancer la simulation à chaque image. Seul lien entre le moteur et la simulation.

var config: SimulationConfig
var simulation: Simulation
var factory: FactorySystem
var network: NetworkSystem
var mistrust: MistrustSystem


func _ready() -> void:
	config = SimulationConfig.load_from_file()
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	var zone: Zone = Zone.load_from_file()
	factory = FactorySystem.new(catalog, zone)
	network = NetworkSystem.new(factory)
	mistrust = MistrustSystem.new()
	mistrust.watch(factory)
	for error: String in config.errors + catalog.errors + zone.errors + network.errors + mistrust.errors:
		push_error("Réglages du jeu : %s" % error)
	simulation = Simulation.new(config)
	simulation.add_system(network)
	simulation.add_system(factory)
	simulation.add_system(mistrust)


func _process(delta: float) -> void:
	simulation.advance(delta)
