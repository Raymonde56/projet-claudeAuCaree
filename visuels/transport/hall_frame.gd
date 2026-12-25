class_name HallFrame
extends Node3D
## Ce qui reste debout de la halle de l'usine : poteaux, poutres et départs de toiture sur le pourtour, pans de mur du
## côté où la carte s'arrête. Rien au-dessus des machines : elles restent lisibles d'en haut.

const COLUMN: StringName = &"hall_column"
const BEAM: StringName = &"hall_beam"
const RIB: StringName = &"hall_rib"
const PANEL: StringName = &"hall_wall"
const BAY: StringName = &"dock_bay"
## Numéro peint sur chaque porte de quai.
const NUMBER_PLACE: Vector3 = Vector3(0.0, 0.46, -0.012)
const NUMBER_SIZE: int = 72
const NUMBER_PIXEL: float = 0.0032
## Longueur de la poutre du modèle, et écart visé entre deux poteaux.
const BEAM_LENGTH: float = 3.0
const RIB_SHARE: float = 0.5
const PANEL_SHARE: float = 0.55
const PICK_SEED: int = 11

## Hauteur de la charpente, pour savoir combien de cellules elle cache.
const HEIGHT: float = 2.3
## Un côté s'efface quand il cache plus de x cellules, et revient quand il en cache moins de y.
const COVER_LIMITS: Vector2 = Vector2(1.2, 0.8)
const FADE_SECONDS: float = 0.3

var _factory: FactorySystem
var _area: Rect2i
var _sides: Array[Frontage] = []


## Un côté de la halle, qui s'efface d'un bloc.
class Frontage extends RefCounted:
	var columns: MultiMesh
	var panels: MultiMesh
	## Portes de quai, face à la cour, et leurs numéros.
	var bays: MultiMesh
	var numbers: Array[Label3D] = []
	var pieces: Array[MultiMeshInstance3D] = []
	## Poteau du coin de départ : il porte aussi le côté précédent, et reste tant que l'un des deux se voit.
	var corner: MultiMesh
	var corner_piece: MultiMeshInstance3D
	var is_hidden: bool = false
	## 0 : là, 1 : effacé.
	var fade: float = 0.0


func setup(factory: FactorySystem, area: Rect2i, material: Material) -> void:
	_factory = factory
	_area = area
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = PICK_SEED
	for index: int in Building.DIRECTIONS.size():
		var beams: Array[Transform3D] = []
		var ribs: Array[Transform3D] = []
		var stops: PackedInt32Array = _get_stops(_area, index)
		for i: int in stops.size() - 1:
			var length: float = stops[i + 1] - stops[i]
			var middle: Transform3D = _get_place(_area, index, (stops[i] + stops[i + 1]) / 2.0)
			beams.append(middle.scaled_local(Vector3(length / BEAM_LENGTH, 1.0, 1.0)))
			# Aucune ferme au coin, où deux d'entre elles se croiseraient, ni du côté des quais, qu'elle cacherait.
			if i > 0 and _is_map_edge(index, stops[i]) and random.randf() < RIB_SHARE:
				ribs.append(_get_place(_area, index, stops[i]))
		var side: Frontage = Frontage.new()
		side.columns = _add_piece(side, COLUMN, material)
		side.panels = _add_piece(side, PANEL, material)
		# Basses comme le muret, elles restent quand le côté s'efface : ce sont elles que l'on vient voir.
		side.bays = SiteBorders.add_copies(self, BAY, material)
		_add_numbers(side, index)
		SiteBorders.set_places(_add_piece(side, BEAM, material), beams)
		SiteBorders.set_places(_add_piece(side, RIB, material), ribs)
		side.corner = SiteBorders.add_copies(self, COLUMN, material)
		side.corner_piece = get_child(-1) as MultiMeshInstance3D
		_sides.append(side)
	refresh()


# Le côté entre la caméra et les machines s'efface ; son ombre et le muret restent, l'usine garde son contour.
func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for index: int in _sides.size():
		var side: Frontage = _sides[index]
		var cover: float = get_cover(index, camera.global_basis.z)
		side.is_hidden = cover > (COVER_LIMITS.y if side.is_hidden else COVER_LIMITS.x)
		var target: float = 1.0 if side.is_hidden else 0.0
		if side.fade != target:
			side.fade = move_toward(side.fade, target, delta / FADE_SECONDS)
			for piece: MultiMeshInstance3D in side.pieces:
				_show_fade(piece, side.fade)
			for corner: int in [index, (index + 1) % _sides.size()]:
				_show_fade(_sides[corner].corner_piece, minf(_sides[corner].fade, _sides[corner - 1].fade))


## Nombre de cellules de l'usine que ce côté cache. `back` : direction de la scène vers la caméra.
static func get_cover(side: int, back: Vector3) -> float:
	var toward: float = Vector2(back.x, back.z).dot(Building.DIRECTIONS[side])
	return INF if back.y <= 0.0 and toward > 0.0 else HEIGHT * toward / maxf(back.y, 0.001)


static func _show_fade(piece: MultiMeshInstance3D, fade: float) -> void:
	piece.transparency = smoothstep(0.0, 1.0, fade)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fade == 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _add_piece(side: Frontage, model_id: StringName, material: Material) -> MultiMesh:
	var copies: MultiMesh = SiteBorders.add_copies(self, model_id, material)
	side.pieces.append(get_child(-1) as MultiMeshInstance3D)
	return copies


## Libère la place devant les quais. À appeler quand un quai est posé ou retiré.
func refresh() -> void:
	for index: int in _sides.size():
		var columns: Array[Transform3D] = get_columns(index)
		var corner: Transform3D = _get_place(_area, index, 0)
		SiteBorders.set_places(_sides[index].corner, columns.filter(func(place: Transform3D) -> bool: return place == corner))
		SiteBorders.set_places(_sides[index].columns, columns.filter(func(place: Transform3D) -> bool: return place != corner))
		var panels: Array[Transform3D] = []
		for step: int in _get_length(_area, index):
			if has_panel(index, step):
				panels.append(_get_place(_area, index, step + 0.5))
		SiteBorders.set_places(_sides[index].panels, panels)
		var bays: Array[Transform3D] = []
		for step: int in _get_length(_area, index):
			if has_bay(index, step):
				bays.append(_get_place(_area, index, step + 0.5))
		SiteBorders.set_places(_sides[index].bays, bays)
		for number: Label3D in _sides[index].numbers:
			number.visible = has_bay(index, number.get_meta(&"step"))


## Poteaux dressés d'un côté : aucun contre un quai.
func get_columns(side: int) -> Array[Transform3D]:
	var columns: Array[Transform3D] = []
	for stop: int in _get_stops(_area, side):
		# Le coin de fin appartient au côté suivant.
		if stop < _get_length(_area, side) and not _is_dock(side, stop) and not _is_dock(side, stop - 1):
			columns.append(_get_place(_area, side, stop))
	return columns


## Vrai si un pan de mur se dresse au bord de cette cellule : seulement là où la carte s'arrête, jamais face à la route.
func has_panel(side: int, index: int) -> bool:
	var cell: Vector2i = get_cell(_area, side, index)
	return _is_map_edge(side, index) and hash(Vector3i(cell.x, cell.y, side)) % 100 < PANEL_SHARE * 100.0


## Vrai si une porte de quai donne sur la route au bord de cette cellule. Le quai du joueur prend sa place.
## Seulement sur une carte à plusieurs lieux : ailleurs, les câbles du joueur passent par ce côté.
func has_bay(side: int, index: int) -> bool:
	return not _factory.zone.region.is_empty() and not _is_dock(side, index) \
			and _factory.zone.roads.has(get_cell(_area, side, index) + Building.DIRECTIONS[side])


func _add_numbers(side: Frontage, index: int) -> void:
	for step: int in _get_length(_area, index):
		if not has_bay(index, step):
			continue
		var number: Label3D = Label3D.new()
		number.text = str(step + 1)
		number.font = UiPalette.TITLE_FONT
		number.font_size = NUMBER_SIZE
		number.pixel_size = NUMBER_PIXEL
		number.outline_size = 0
		number.modulate = UiPalette.FOG
		number.shaded = true
		number.transform = _get_place(_area, index, step + 0.5) * Transform3D(Basis(Vector3.UP, PI), NUMBER_PLACE)
		number.set_meta(&"step", step)
		add_child(number)
		side.numbers.append(number)


## Place de tous les poteaux d'une halle, même de ceux qui s'effacent devant un quai : un câble doit les éviter.
static func find_posts(area: Rect2i) -> PackedVector2Array:
	var posts: PackedVector2Array = []
	for side: int in Building.DIRECTIONS.size():
		for stop: int in _get_stops(area, side):
			var place: Vector3 = _get_place(area, side, stop).origin
			posts.append(Vector2(place.x, place.z))
	return posts


## Cellule du bord, comptée dans le sens des aiguilles d'une montre vu d'en haut.
static func get_cell(area: Rect2i, side: int, index: int) -> Vector2i:
	var out: Vector2i = Building.DIRECTIONS[side]
	var way: Vector2i = Vector2i(-out.y, out.x)
	var last: Vector2i = area.end - Vector2i.ONE
	var corner: Vector2i = Vector2i(
		last.x if out.x + (-way.x) > 0 else area.position.x,
		last.y if out.y + (-way.y) > 0 else area.position.y,
	)
	return corner + way * index


func _is_map_edge(side: int, index: int) -> bool:
	return not _factory.zone.contains(get_cell(_area, side, index) + Building.DIRECTIONS[side])


static func _get_length(area: Rect2i, side: int) -> int:
	return area.size.y if Building.DIRECTIONS[side].x != 0 else area.size.x


# Joints entre cellules où se dresse un poteau, coins compris.
static func _get_stops(area: Rect2i, side: int) -> PackedInt32Array:
	var length: int = _get_length(area, side)
	var count: int = maxi(roundi(length / BEAM_LENGTH), 1)
	var stops: PackedInt32Array = []
	for i: int in count + 1:
		stops.append(roundi(float(length * i) / count))
	return stops


# `along` : distance depuis le début du côté, en cellules. L'intérieur de l'usine est vers +Z du modèle.
static func _get_place(area: Rect2i, side: int, along: float) -> Transform3D:
	var out: Vector2 = Building.DIRECTIONS[side]
	var way: Vector2 = Vector2(-out.y, out.x)
	var point: Vector2 = Vector2(get_cell(area, side, 0)) + way * (along - 0.5) + out * SiteBorders.WALL_OFFSET
	return Transform3D(Basis(Vector3(way.x, 0.0, way.y), Vector3.UP, Vector3(-out.x, 0.0, -out.y)), Vector3(point.x, 0.0, point.y))


func _is_dock(side: int, index: int) -> bool:
	if index < 0 or index >= _get_length(_area, side):
		return false
	var building: Building = _factory.get_building_at(get_cell(_area, side, index))
	return building != null and building.is_dock() and building.rotation_steps == side
