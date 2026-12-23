extends Node3D
## Salle grise provisoire : montre que la simulation tourne et que le rendu interpole entre ses ticks.

const DEGREES_PER_TICK: float = 9.0

@onready var _machine: Node3D = $Machine
@onready var _status: Label = $Interface/Status


func _process(_delta: float) -> void:
	var simulation: Simulation = SimulationRunner.simulation
	var smooth_tick: float = simulation.tick + simulation.get_interpolation()
	_machine.rotation.y = deg_to_rad(fmod(smooth_tick * DEGREES_PER_TICK, 360.0))
	_status.text = "Tick %d   %d images/s" % [simulation.tick, roundi(Engine.get_frames_per_second())]
