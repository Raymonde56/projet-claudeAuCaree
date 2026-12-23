class_name JamLight
extends RefCounted
## Voyant orange d'un trieur coincé : un cadre fermé autour du plateau du côté bouché, ou autour de l'œil
## de lecture si aucune sortie ne veut de l'objet. La forme change en plus de la couleur : au repos, un côté
## trié n'a que deux barres blanches.

const SHADER: Shader = preload("res://visuels/convoyeurs/jam_light.gdshader")
## Cadre intérieur, dans le repère du côté : épaisseur vers l'extérieur, puis largeur. Repris de jonctions.py.
const TRAY_OPENING: Vector2 = Vector2(0.144, 0.262)
const READER_OPENING: Vector2 = Vector2(0.082, 0.162)
const FRAME_WIDTH: float = 0.032
const FRAME_HEIGHT: float = 0.03
const TRAY_CENTER: Vector2 = Vector2(SortSigns.TRAY_DISTANCE, 0.498)
const READER_CENTER: Vector2 = Vector2(0.4, 0.462)


static func make_material() -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("lamp_color", FactoryMaterials.SODIUM_LAMP)
	return material


## `is_reader` : cadre de l'œil de lecture au lieu de celui d'un plateau.
static func build(is_reader: bool, material: Material) -> ArrayMesh:
	var opening: Vector2 = READER_OPENING if is_reader else TRAY_OPENING
	var builder: SurfaceTool = SurfaceTool.new()
	for direction: float in [-1.0, 1.0]:
		var long_bar: Vector3 = Vector3(opening.x + FRAME_WIDTH * 2.0, FRAME_HEIGHT, FRAME_WIDTH)
		_add_bar(builder, long_bar, Vector3(0.0, 0.0, direction * (opening.y + FRAME_WIDTH) / 2.0))
		var cross_bar: Vector3 = Vector3(FRAME_WIDTH, FRAME_HEIGHT, opening.y)
		_add_bar(builder, cross_bar, Vector3(direction * (opening.x + FRAME_WIDTH) / 2.0, 0.0, 0.0))
	builder.set_material(material)
	return builder.commit()


## Place du voyant dans le repère de la pièce. `side` : quart de tour depuis l'avant (voir JunctionMesh).
static func get_transform(side: int, is_reader: bool) -> Transform3D:
	var place: Vector2 = READER_CENTER if is_reader else TRAY_CENTER
	var turn: Basis = Basis(Vector3.UP, -side * PI / 2.0)
	return Transform3D(turn, turn * Vector3(place.x, place.y, 0.0))


static func _add_bar(builder: SurfaceTool, size: Vector3, center: Vector3) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	builder.append_from(box, 0, Transform3D(Basis.IDENTITY, center))
