extends TestCase
## Fusionneurs, répartiteurs et trieurs : modèles, icônes et plateaux.

const PIECES: Array[StringName] = [&"merger_2", &"merger_3", &"splitter_2", &"splitter_3",
		&"sort_merger_2", &"sort_merger_3", &"sort_splitter_2", &"sort_splitter_3"]
const HALF_CELL: float = 0.5
const RESOURCES: Array[StringName] = [&"metal", &"plate", &"silicon", &"circuit", &"module"]
const TOLERANCE: float = 0.001


func test_every_piece_has_a_model_and_an_icon() -> void:
	for piece: StringName in PIECES:
		check(ModelLibrary.has_model(piece), "modèle manquant : %s" % piece)
		check(UiPalette.get_icon(piece) != null, "icône manquante : %s" % piece)
		var box: AABB = ModelLibrary.get_mesh(piece).get_aabb()
		check(box.position.x >= -HALF_CELL - TOLERANCE and box.end.x <= HALF_CELL + TOLERANCE, "%s dépasse en x" % piece)
		check(box.position.z >= -HALF_CELL - TOLERANCE and box.end.z <= HALF_CELL + TOLERANCE, "%s dépasse en z" % piece)


## Un objet doit passer sous les portiques sans les toucher.
func test_items_fit_under_the_hoods() -> void:
	const HOOD_BOTTOM: float = 0.43
	for resource: StringName in RESOURCES:
		var top: float = ConveyorMesh.HEIGHT + ModelLibrary.get_mesh(resource).get_aabb().end.y
		check(top < HOOD_BOTTOM, "%s monte à %.2f" % [resource, top])


func test_moving_parts_stay_in_the_cell() -> void:
	var meshes: Array[ArrayMesh] = [
		JunctionMesh.build_merger([JunctionMesh.BACK, JunctionMesh.LEFT, JunctionMesh.RIGHT], null, null),
		JunctionMesh.build_splitter([JunctionMesh.FRONT, JunctionMesh.LEFT, JunctionMesh.RIGHT], null, null),
		JunctionMesh.build_wheels(null),
	]
	for mesh: ArrayMesh in meshes:
		var box: AABB = mesh.get_aabb()
		check(maxf(absf(box.position.x), box.end.x) <= HALF_CELL + TOLERANCE, "largeur : %s" % box)
		check(maxf(absf(box.position.z), box.end.z) <= HALF_CELL + TOLERANCE, "profondeur : %s" % box)
		check(box.end.y <= ConveyorMesh.HEIGHT + TOLERANCE, "hauteur : %s" % box)


func test_signs_sit_above_their_side() -> void:
	var expected: Dictionary[int, Vector3] = {JunctionMesh.FRONT: Vector3.RIGHT, JunctionMesh.RIGHT: Vector3.BACK,
			JunctionMesh.BACK: Vector3.LEFT, JunctionMesh.LEFT: Vector3.FORWARD}
	for side: int in expected:
		var place: Vector3 = SortSigns.get_transform(side, &"metal").origin
		var flat: Vector3 = Vector3(place.x, 0.0, place.z)
		check(flat.distance_to(expected[side] * SortSigns.TRAY_DISTANCE) < TOLERANCE, "côté %d : %s" % [side, place])


## Le voyant se pose sur le côté bouché, sans dépasser de la cellule.
func test_jam_light_frames_the_blocked_side() -> void:
	for is_reader: bool in [false, true]:
		var mesh: ArrayMesh = JamLight.build(is_reader, null)
		for side: int in JunctionMesh.SIDES:
			var box: AABB = JamLight.get_transform(side, is_reader) * mesh.get_aabb()
			var outward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, -side * PI / 2.0)
			check(box.get_center().dot(outward) > 0.3, "voyant loin du côté %d" % side)
			check(absf(box.position.x) <= HALF_CELL + TOLERANCE and box.end.x <= HALF_CELL + TOLERANCE, "dépasse : %s" % box)
			check(absf(box.position.z) <= HALF_CELL + TOLERANCE and box.end.z <= HALF_CELL + TOLERANCE, "dépasse : %s" % box)


## L'aiguille de la porte tourne au-dessus des objets, sans sortir de sa cellule.
func test_gate_arm_clears_the_items() -> void:
	const ARM_HEIGHT: float = 0.424
	var box: AABB = ModelLibrary.get_mesh(&"gate_arm").get_aabb()
	for resource: StringName in RESOURCES:
		var top: float = ConveyorMesh.HEIGHT + ModelLibrary.get_mesh(resource).get_aabb().end.y
		check(top < ARM_HEIGHT + box.position.y, "%s touche l'aiguille" % resource)
	check(maxf(box.end.x, box.end.z) <= HALF_CELL, "l'aiguille dépasse")
