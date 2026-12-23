extends Node3D
## Quartier menacé ou privé de courant, en rendu provisoire. La version définitive est au rôle B.

const WARNING_COLOR: Color = Color(0.9, 0.58, 0.2)
const DARK_COLOR: Color = Color(0.04, 0.05, 0.08, 0.6)
const BORDER_WIDTH: float = 0.12
const SHADE_HEIGHT: float = 0.03
const BLINKS_PER_SECOND: float = 1.5

var _blackout: BlackoutSystem
var _shade: MeshInstance3D
var _border: Array[MeshInstance3D] = []


func setup(blackout: BlackoutSystem) -> void:
	_blackout = blackout
	_shade = _make_plate(DARK_COLOR)
	for i: int in 4:
		_border.append(_make_plate(WARNING_COLOR))


func refresh() -> void:
	visible = _blackout.district != null
	if not visible:
		return
	_shade.visible = _blackout.is_dark
	# Le cadre clignote pendant l'alerte, puis reste fixe.
	var lit: bool = _blackout.phase != BlackoutSystem.Phase.WARNING or fposmod(_blackout.time_left * BLINKS_PER_SECOND, 1.0) < 0.6
	var area: Rect2 = Rect2(_blackout.district.area)
	area.position -= Vector2.ONE / 2.0
	_place(_shade, area)
	var across: Vector2 = Vector2(area.size.x, BORDER_WIDTH)
	var along: Vector2 = Vector2(BORDER_WIDTH, area.size.y)
	_place(_border[0], Rect2(area.position, across))
	_place(_border[1], Rect2(Vector2(area.position.x, area.end.y - BORDER_WIDTH), across))
	_place(_border[2], Rect2(area.position, along))
	_place(_border[3], Rect2(Vector2(area.end.x - BORDER_WIDTH, area.position.y), along))
	for side: MeshInstance3D in _border:
		side.visible = lit


func _place(plate: MeshInstance3D, area: Rect2) -> void:
	var center: Vector2 = area.get_center()
	plate.position = Vector3(center.x, SHADE_HEIGHT, center.y)
	(plate.mesh as BoxMesh).size = Vector3(area.size.x, SHADE_HEIGHT, area.size.y)


func _make_plate(color: Color) -> MeshInstance3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plate: MeshInstance3D = MeshInstance3D.new()
	plate.mesh = BoxMesh.new()
	plate.material_override = material
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plate)
	return plate
