class_name SortSigns
extends RefCounted
## Ce que montre le plateau d'un côté trié : la ressource choisie en miniature, « tout le reste » ou « fermé ».

const REST: StringName = &"sort_rest"
const CLOSED: StringName = &"sort_closed"
## Centre du plateau : distance au centre de la cellule, hauteur. Repris de jonctions.py.
const TRAY_DISTANCE: float = 0.395
const TRAY_HEIGHT: float = 0.4945
## Taille d'une ressource posée sur le plateau. Les signes sont déjà à la bonne taille.
const SAMPLE_SCALE: float = 0.62


## Place du signe dans le repère de la pièce. `side` : quart de tour depuis l'avant (voir JunctionMesh).
static func get_transform(side: int, sign_id: StringName) -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, -side * PI / 2.0)
	var size: float = 1.0 if sign_id in [REST, CLOSED] else SAMPLE_SCALE
	return Transform3D(turn.scaled_local(Vector3.ONE * size), turn * Vector3(TRAY_DISTANCE, TRAY_HEIGHT, 0.0))
