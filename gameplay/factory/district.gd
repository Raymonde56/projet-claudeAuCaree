class_name District
extends RefCounted
## Quartier d'une zone : une partie du terrain alimentée par la même ligne électrique.

var id: StringName
var display_name: String
var area: Rect2i


func _init(new_id: StringName, new_name: String, new_area: Rect2i) -> void:
	id = new_id
	display_name = new_name
	area = new_area


func contains(cell: Vector2i) -> bool:
	return area.has_point(cell)
