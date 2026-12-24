class_name FiguresView
extends Node3D
## Tous les personnages : opérateurs des machines, habitants entrés dans la zone, familles sur la route.

## Volume visible autour de la zone : les ouvriers renvoyés s'éloignent au-delà du bord.
const MARGIN: float = 12.0
const HEIGHT: float = 3.0

@export var effects_feel: EffectsFeel

var operators: OperatorsView = OperatorsView.new()
var visitors: VisitorsView = VisitorsView.new()
var families: FamiliesView = FamiliesView.new()


func setup(factory: FactorySystem, network: NetworkSystem, sabotage: SabotageSystem, infiltration: InfiltrationSystem) -> void:
	var area: AABB = AABB(Vector3(-MARGIN, -1.0, -MARGIN),
			Vector3(factory.zone.size.x + 2.0 * MARGIN, HEIGHT, factory.zone.size.y + 2.0 * MARGIN))
	add_child(operators)
	add_child(visitors)
	add_child(families)
	operators.setup(factory, network, sabotage, area)
	visitors.setup(sabotage, infiltration, factory, network, operators, effects_feel.hit_interval, area)
	families.setup(factory, sabotage.paths, operators, area)


## À appeler à chaque image, après MachinesView.refresh(), qui met le réseau à jour.
func refresh(simulation: Simulation) -> void:
	var interpolation: float = simulation.get_interpolation()
	var game_time: float = (simulation.tick + interpolation) * simulation.tick_duration
	operators.refresh(game_time)
	visitors.refresh(game_time, interpolation, simulation.tick_duration)
	families.refresh(game_time)
