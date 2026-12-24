class_name TransportSettings
extends RefCounted
## Réglages du transport par camions. Source : data/transport.json.

const DEFAULT_PATH: String = "res://data/transport.json"
const SCHEMA: Dictionary = {
	"truck": {
		"cost": TYPE_FLOAT, "capacity": TYPE_FLOAT, "speed": TYPE_FLOAT, "acceleration": TYPE_FLOAT, "braking": TYPE_FLOAT,
		"side_acceleration": TYPE_FLOAT, "corner_radius": TYPE_FLOAT, "seconds_per_item": TYPE_FLOAT, "patience_seconds": TYPE_FLOAT,
		"departure_seconds": TYPE_FLOAT,
	},
	"dock_capacity": TYPE_FLOAT,
	"buildings": {JsonFile.ANY: {"kind": TYPE_STRING, "cost": TYPE_FLOAT}},
}

var truck_cost: int
var capacity: int
## En cellules par seconde.
var speed: float
var acceleration: float
var braking: float
## Accélération de côté tolérée dans un virage : elle fixe sa vitesse.
var side_acceleration: float
var corner_radius: float
var seconds_per_item: float
## Un camion chargé en partie attend le reste ce temps-là, puis part.
var patience_seconds: float
## Pause entre le dernier item et le départ.
var departure_seconds: float
var dock_capacity: int
## Bâtiments que seules les zones avec des routes proposent.
var types: Dictionary[StringName, BuildingType] = {}
var errors: Array[String] = []


static func load_from_file(path: String = DEFAULT_PATH) -> TransportSettings:
	var settings: TransportSettings = TransportSettings.new()
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, settings.errors)
	if settings.errors.is_empty():
		settings._read(values)
	return settings


func _read(values: Dictionary) -> void:
	var truck: Dictionary = values["truck"]
	truck_cost = int(truck["cost"])
	capacity = int(truck["capacity"])
	speed = truck["speed"]
	acceleration = truck["acceleration"]
	braking = truck["braking"]
	side_acceleration = truck["side_acceleration"]
	corner_radius = truck["corner_radius"]
	seconds_per_item = truck["seconds_per_item"]
	patience_seconds = truck["patience_seconds"]
	departure_seconds = truck["departure_seconds"]
	dock_capacity = int(values["dock_capacity"])
	for key: String in ["capacity", "speed", "acceleration", "braking", "side_acceleration", "seconds_per_item"]:
		if truck[key] <= 0.0:
			errors.append("transport.json > truck > %s doit être positif" % key)
	for type_id: String in values["buildings"]:
		types[StringName(type_id)] = BuildingType.from_dictionary(type_id, values["buildings"][type_id])
