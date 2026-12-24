class_name WorksView
extends Node
## Fait monter les grands chantiers morceau par morceau, au fil des livraisons. Lit la simulation, sans la modifier.
##
## Un modèle de chantier contient « S<étape>_<rang> » pour chaque morceau et « Scaffold » pour l'échafaudage, démonté
## à la fin. Les lampes restent éteintes jusqu'à la mise en service.

const SCAFFOLD: StringName = &"Scaffold"
## Un morceau descend à sa place depuis cette hauteur.
const DROP: float = 0.45
const DROP_SECONDS: float = 0.7

## Un morceau du modèle : visible à partir de cette part de cette étape.
class Piece:
	var mesh: MeshInstance3D
	var stage: int
	var share: float
	## 0 = en l'air, 1 = posé.
	var placed: float = 0.0

var _works: WorksSystem
var _machines: MachinesView
var _pieces: Dictionary[StringName, Array] = {}


func setup(works: WorksSystem, machines: MachinesView) -> void:
	_works = works
	_machines = machines
	for id: StringName in works.works:
		_pieces[id] = _list_pieces(works.works[id])
		for piece: Piece in _pieces[id]:
			# Une partie reprise montre l'ouvrage tel qu'il était, sans rejouer sa construction.
			piece.placed = 1.0 if _is_due(piece, works.works[id]) else 0.0
			_show(piece)


## À appeler à chaque image. `delta` : secondes réelles.
func refresh(delta: float) -> void:
	for id: StringName in _pieces:
		var work: WorksSystem.Work = _works.works[id]
		var model: MachineModel = _machines.get_model(work.site.id)
		model.is_dark = not work.is_finished()
		model.get_part(SCAFFOLD).visible = not work.is_finished()
		for piece: Piece in _pieces[id]:
			if piece.placed < 1.0 and _is_due(piece, work):
				piece.placed = minf(piece.placed + delta / DROP_SECONDS, 1.0)
				_show(piece)


func _list_pieces(work: WorksSystem.Work) -> Array[Piece]:
	var pieces: Array[Piece] = []
	var model: MachineModel = _machines.get_model(work.site.id)
	for stage: int in work.stages.size():
		var meshes: Array[MeshInstance3D] = []
		while model.get_part("S%d_%d" % [stage + 1, meshes.size()]) != null:
			meshes.append(model.get_part("S%d_%d" % [stage + 1, meshes.size()]))
		for rank: int in meshes.size():
			var piece: Piece = Piece.new()
			piece.mesh = meshes[rank]
			piece.stage = stage
			piece.share = float(rank + 1) / meshes.size()
			pieces.append(piece)
	return pieces


func _is_due(piece: Piece, work: WorksSystem.Work) -> bool:
	return work.stage > piece.stage or (work.stage == piece.stage and work.get_stage_share() >= piece.share)


func _show(piece: Piece) -> void:
	piece.mesh.visible = piece.placed > 0.0
	piece.mesh.position.y = DROP * (1.0 - ease(piece.placed, 0.3))
