class_name ThreatEffects
extends Node3D
## Effets des menaces : machine détruite, câble coupé, quartier éteint. Réagit aux signaux d'Events et lit
## la simulation, sans jamais la modifier.

## Niveau de la lampe d'un bâtiment pendant une coupure : 1 = normal, 0 = éteinte. Émis quand il change.
signal lamp_level_changed(building_id: int, level: float)

const SPARK: Shader = preload("res://visuels/effets/spark.gdshader")
const DUST: Shader = preload("res://visuels/effets/dust.gdshader")
const SPARK_CAPACITY: int = 1024
const DEBRIS_CAPACITY: int = 192
const DUST_CAPACITY: int = 320
const LONGEST_LIFE: float = 4.0
## Hauteur et marge du volume visible autour de la zone.
const EFFECT_HEIGHT: float = 8.0
const MARGIN: float = 6.0
const DEBRIS_ROUGHNESS: float = 0.85

@export var feel: EffectsFeel

var sparks: ParticleLayer
var debris: ParticleLayer
var dust: ParticleLayer
var flashes: FlashLights
var machines: MachineEffects
var cables: CableEffects
var districts: BlackoutEffects


func setup(factory: FactorySystem, network: NetworkSystem, sabotage: SabotageSystem, blackout: BlackoutSystem) -> void:
	var area: AABB = AABB(Vector3(-MARGIN, -1.0, -MARGIN),
			Vector3(factory.zone.size.x + 2.0 * MARGIN, EFFECT_HEIGHT, factory.zone.size.y + 2.0 * MARGIN))
	sparks = ParticleLayer.new(_make_quad(SPARK), SPARK_CAPACITY, LONGEST_LIFE, area, {&"gravity": 9.0, &"drag": 0.7, &"bounce": 0.4, &"stretch": 0.035})
	debris = ParticleLayer.new(_make_debris(), DEBRIS_CAPACITY, LONGEST_LIFE, area, {&"gravity": 9.8, &"drag": 0.3, &"bounce": 0.3, &"spin": 16.0})
	dust = ParticleLayer.new(_make_quad(DUST), DUST_CAPACITY, LONGEST_LIFE, area, {&"gravity": -0.12, &"drag": 3.2, &"bounce": 0.0})
	flashes = FlashLights.new(feel)
	machines = MachineEffects.new(feel, factory, sabotage, sparks, debris, dust, flashes)
	cables = CableEffects.new(feel, factory, network, sparks, area)
	districts = BlackoutEffects.new(feel, factory, blackout)
	districts.lamp_level_changed.connect(lamp_level_changed.emit)
	for child: Node in [districts, debris, dust, cables, sparks, flashes]:
		add_child(child)


## `speed` est la vitesse de jeu : tout se fige en pause.
func refresh(delta: float, speed: float) -> void:
	for layer: ParticleLayer in [sparks, debris, dust]:
		layer.speed_scale = speed
	var game_delta: float = delta * speed
	machines.refresh(game_delta)
	cables.refresh(game_delta)
	districts.refresh(game_delta)
	flashes.refresh(game_delta)


func _make_quad(shader: Shader) -> QuadMesh:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	quad.material = material
	return quad


func _make_debris() -> BoxMesh:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = DEBRIS_ROUGHNESS
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, 0.35, 0.7)
	box.material = material
	return box
