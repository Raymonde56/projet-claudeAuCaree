extends Node
## Fait avancer la simulation à chaque image. Seul lien entre le moteur et la simulation.

var config: SimulationConfig
var simulation: Simulation


func _ready() -> void:
	config = SimulationConfig.load_from_file()
	for error: String in config.errors:
		push_error("Réglages de la simulation : %s" % error)
	simulation = Simulation.new(config)


func _process(delta: float) -> void:
	simulation.advance(delta)
