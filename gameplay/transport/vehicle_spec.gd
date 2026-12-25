class_name VehicleSpec
extends RefCounted
## Réglages d'une sorte de véhicule, camion ou train, lus dans data/transport.json.

const SCHEMA: Dictionary = {
	"cost": TYPE_FLOAT, "capacity": TYPE_FLOAT, "cells_per_second": TYPE_FLOAT, "gap": TYPE_FLOAT,
	"dock_seconds": TYPE_FLOAT, "patience_seconds": TYPE_FLOAT, "max_per_line": TYPE_FLOAT, "shortest_way": TYPE_FLOAT,
}

var cost: int
var capacity: int
var speed: float
## Distance gardée avec le véhicule de devant, en cellules.
var gap: float
## Durée d'un chargement ou d'un déchargement.
var dock_seconds: float
## Un véhicule à moitié vide part au bout de ce temps.
var patience: float
var max_per_line: int
var shortest_way: int


func _init(values: Dictionary) -> void:
	cost = int(values["cost"])
	capacity = int(values["capacity"])
	speed = values["cells_per_second"]
	gap = values["gap"]
	dock_seconds = values["dock_seconds"]
	patience = values["patience_seconds"]
	max_per_line = int(values["max_per_line"])
	shortest_way = int(values["shortest_way"])


func is_valid() -> bool:
	return speed > 0.0 and capacity >= 1 and max_per_line >= 1 and max_per_line * gap <= 2.0 * shortest_way
