class_name CableEffects
extends MultiMeshInstance3D
## Câbles coupés qui grésillent : des arcs brefs aux deux bouts, des étincelles qui tombent, puis le silence.
## La forme et la couleur du câble lui-même appartiennent à la vue réseau.

const ARC: Shader = preload("res://visuels/effets/cable_arc.gdshader")
const ENDS: int = 2
const FIRST_CAPACITY: int = 16
const ARC_LENGTH: float = 0.42
## Un arc change de forme à ce rythme.
const JOLTS_PER_SECOND: float = 18.0
const SAG: float = -0.35


## Un câble coupé : ses deux bouts, et son rythme.
class Cut:
	var ends: Array[Vector3] = []
	var directions: Array[Vector3] = []
	## Secondes avant de changer : fin du grésillement, ou fin du silence.
	var wait: float = 0.0
	var is_live: bool = false
	var live_end: int = 0


var _feel: EffectsFeel
var _network: NetworkSystem
var _sparks: ParticleLayer
var _cuts: Dictionary[int, Cut] = {}
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0


func _init(feel: EffectsFeel, network: NetworkSystem, sparks: ParticleLayer, area: AABB) -> void:
	_feel = feel
	_network = network
	_sparks = sparks
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = ARC
	var quad: QuadMesh = QuadMesh.new()
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.custom_aabb = area
	multimesh.instance_count = FIRST_CAPACITY
	multimesh.visible_instance_count = 0
	custom_aabb = area
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	Events.network_link_changed.connect(_on_link_changed)
	Events.network_link_removed.connect(_remove)
	for link: NetworkLink in network.links.values():
		if link.state == NetworkLink.CUT:
			_add(link)


func count_cuts() -> int:
	return _cuts.size()


func refresh(delta: float) -> void:
	_time += delta
	var index: int = 0
	for cut: Cut in _cuts.values():
		cut.wait -= delta
		if cut.wait <= 0.0:
			_switch(cut)
		if cut.is_live:
			index = _draw_arc(cut, index)
	multimesh.visible_instance_count = index


func _on_link_changed(id: int, state: StringName) -> void:
	if state != NetworkLink.CUT:
		_remove(id)
	elif not _cuts.has(id):
		var cut: Cut = _add(_network.links[id])
		for end: int in ENDS:
			_sparks.burst(cut.ends[end], _feel.cut_sparks / ENDS, Vector2(0.6, 4.0), Vector2(0.01, 0.024), Vector2(0.4, 0.9), Color.WHITE, 0.1, 0.03)


func _add(link: NetworkLink) -> Cut:
	var from: Vector3 = Vector3(link.from.cell.x, _feel.cable_end_height, link.from.cell.y)
	var to: Vector3 = Vector3(link.to.cell.x, _feel.cable_end_height, link.to.cell.y)
	var direction: Vector3 = from.direction_to(to)
	var cut: Cut = Cut.new()
	cut.ends = [from.lerp(to, 0.5) - direction * _feel.cable_gap / 2.0, from.lerp(to, 0.5) + direction * _feel.cable_gap / 2.0]
	cut.directions = [direction, -direction]
	_cuts[link.id] = cut
	if _cuts.size() > multimesh.instance_count:
		multimesh.instance_count *= 2
	return cut


func _remove(id: int) -> void:
	_cuts.erase(id)


func _switch(cut: Cut) -> void:
	cut.is_live = not cut.is_live
	var limits: Vector2 = _feel.crackle_seconds if cut.is_live else _feel.silence_seconds
	cut.wait = _random.randf_range(limits.x, limits.y)
	if cut.is_live:
		cut.live_end = _random.randi_range(0, ENDS - 1)
		_sparks.burst(cut.ends[cut.live_end], _feel.crackle_sparks, Vector2(0.3, 2.2), Vector2(0.008, 0.02), Vector2(0.35, 0.8), Color.WHITE, 0.6, 0.03)


func _draw_arc(cut: Cut, index: int) -> int:
	var jolt: float = floorf(_time * JOLTS_PER_SECOND) + index
	var along: Vector3 = (cut.directions[cut.live_end] + Vector3.UP * SAG).normalized() * ARC_LENGTH
	multimesh.set_instance_transform(index, Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), cut.ends[cut.live_end]))
	multimesh.set_instance_custom_data(index, Color(_get_strength(jolt), fposmod(jolt, 64.0), 0.0))
	return index + 1


# Force inégale d'un sursaut à l'autre, parfois presque nulle.
func _get_strength(jolt: float) -> float:
	return 0.25 + 0.75 * fposmod(sin(jolt * 12.9898) * 43758.5453, 1.0)
