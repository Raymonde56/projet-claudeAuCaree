class_name HallFrame
extends Node3D
## Ce qui reste debout de la halle de l'usine : poteaux, poutres et départs de toiture sur le pourtour, pans de mur du
## côté où la carte s'arrête. Rien au-dessus des machines : elles restent lisibles d'en haut.

const COLUMN: StringName = &"hall_column"
const BEAM: StringName = &"hall_beam"
const RIB: StringName = &"hall_rib"
const PANEL: StringName = &"hall_wall"
## Longueur de la poutre du modèle, et écart visé entre deux poteaux.
const BEAM_LENGTH: float = 3.0
const RIB_SHARE: float = 0.5
const PANEL_SHARE: float = 0.55
const PICK_SEED: int = 11

var _factory: FactorySystem
var _area: Rect2i
var _columns: MultiMesh
var _panels: MultiMesh


func setup(factory: FactorySystem, area: Rect2i, material: Material) -> void:
	_factory = factory
	_area = area
	_columns = SiteBorders.add_copies(self, COLUMN, material)
	_panels = SiteBorders.add_copies(self, PANEL, material)
	var beams: Array[Transform3D] = []
	var ribs: Array[Transform3D] = []
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = PICK_SEED
	for side: int in Building.DIRECTIONS.size():
		var stops: PackedInt32Array = _get_stops(side)
		for i: int in stops.size() - 1:
			var length: float = stops[i + 1] - stops[i]
			var middle: Transform3D = _get_place(side, (stops[i] + stops[i + 1]) / 2.0)
			beams.append(middle.scaled_local(Vector3(length / BEAM_LENGTH, 1.0, 1.0)))
			# Aucune ferme au coin, où deux d'entre elles se croiseraient, ni du côté des quais, qu'elle cacherait.
			if i > 0 and _is_map_edge(side, stops[i]) and random.randf() < RIB_SHARE:
				ribs.append(_get_place(side, stops[i]))
	SiteBorders.set_places(SiteBorders.add_copies(self, BEAM, material), beams)
	SiteBorders.set_places(SiteBorders.add_copies(self, RIB, material), ribs)
	refresh()


## Libère la place devant les quais. À appeler quand un quai est posé ou retiré.
func refresh() -> void:
	var columns: Array[Transform3D] = []
	var panels: Array[Transform3D] = []
	for side: int in Building.DIRECTIONS.size():
		for stop: int in _get_stops(side):
			# Le coin de fin appartient au côté suivant.
			if stop < _get_length(side) and not _is_dock(side, stop) and not _is_dock(side, stop - 1):
				columns.append(_get_place(side, stop))
		for index: int in _get_length(side):
			if has_panel(side, index):
				panels.append(_get_place(side, index + 0.5))
	SiteBorders.set_places(_columns, columns)
	SiteBorders.set_places(_panels, panels)


## Vrai si un pan de mur se dresse au bord de cette cellule : seulement là où la carte s'arrête, jamais face à la route.
func has_panel(side: int, index: int) -> bool:
	var cell: Vector2i = get_cell(side, index)
	return _is_map_edge(side, index) and hash(Vector3i(cell.x, cell.y, side)) % 100 < PANEL_SHARE * 100.0


## Cellule du bord, comptée dans le sens des aiguilles d'une montre vu d'en haut.
func get_cell(side: int, index: int) -> Vector2i:
	var out: Vector2i = Building.DIRECTIONS[side]
	var way: Vector2i = Vector2i(-out.y, out.x)
	var last: Vector2i = _area.end - Vector2i.ONE
	var corner: Vector2i = Vector2i(
		last.x if out.x + (-way.x) > 0 else _area.position.x,
		last.y if out.y + (-way.y) > 0 else _area.position.y,
	)
	return corner + way * index


func _is_map_edge(side: int, index: int) -> bool:
	return not _factory.zone.contains(get_cell(side, index) + Building.DIRECTIONS[side])


func _get_length(side: int) -> int:
	return _area.size.y if Building.DIRECTIONS[side].x != 0 else _area.size.x


# Joints entre cellules où se dresse un poteau, coins compris.
func _get_stops(side: int) -> PackedInt32Array:
	var length: int = _get_length(side)
	var count: int = maxi(roundi(length / BEAM_LENGTH), 1)
	var stops: PackedInt32Array = []
	for i: int in count + 1:
		stops.append(roundi(float(length * i) / count))
	return stops


# `along` : distance depuis le début du côté, en cellules. L'intérieur de l'usine est vers +Z du modèle.
func _get_place(side: int, along: float) -> Transform3D:
	var out: Vector2 = Building.DIRECTIONS[side]
	var way: Vector2 = Vector2(-out.y, out.x)
	var point: Vector2 = Vector2(get_cell(side, 0)) + way * (along - 0.5) + out * SiteBorders.WALL_OFFSET
	return Transform3D(Basis(Vector3(way.x, 0.0, way.y), Vector3.UP, Vector3(-out.x, 0.0, -out.y)), Vector3(point.x, 0.0, point.y))


func _is_dock(side: int, index: int) -> bool:
	if index < 0 or index >= _get_length(side):
		return false
	var building: Building = _factory.get_building_at(get_cell(side, index))
	return building != null and building.is_dock() and building.rotation_steps == side
