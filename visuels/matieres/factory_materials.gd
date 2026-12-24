class_name FactoryMaterials
extends RefCounted
## Palette et matières de la direction artistique (CLAUDE.md §2), dans un seul endroit.

## Numéro écrit dans UV.x par assets/modeles/source/forme.py : garder le même ordre.
enum Id { CONCRETE, STEEL, PAINT, RUBBER, COPPER, ENAMEL, GLASS, SIGNAL, EMBER, ORE, SHADOW, SODIUM, CLOTH, SKIN, COVERALL, HOOD, SCARF, NEW_STEEL, WOOD, LEAF }

const RUST: Color = Color("8e4a2a")
const SODIUM_LAMP: Color = Color("e39b3b")
const AI_SIGNAL: Color = Color("e8f1ea")
const EMBER_GLOW: Color = Color("f0762b")
const DUST: Color = Color("a29b8c")

const WEAR_SHADER: Shader = preload("res://visuels/matieres/usure.gdshader")
const GROUND_SHADER: Shader = preload("res://visuels/matieres/sol.gdshader")
const NOISE: Texture2D = preload("res://assets/textures/bruit_usure.png")

## Matière -> [couleur usée, couleur propre, métal, rugosité usée, rugosité propre, part de rouille].
const TABLE: Dictionary[int, Array] = {
	Id.CONCRETE: [Color("8c8a84"), Color("9a9c97"), 0.0, 0.92, 0.65, 0.0],
	Id.STEEL: [Color("747a7a"), Color("8f9694"), 0.7, 0.55, 0.36, 0.6],
	Id.PAINT: [Color("66776e"), Color("788a80"), 0.1, 0.6, 0.42, 0.42],
	Id.RUBBER: [Color("2f302f"), Color("333534"), 0.0, 0.88, 0.7, 0.0],
	Id.COPPER: [Color("b06a3e"), Color("c47a48"), 0.8, 0.5, 0.28, 0.0],
	Id.ENAMEL: [Color("cdd5cf"), Color("dbe3dd"), 0.0, 0.4, 0.32, 0.0],
	Id.GLASS: [Color("7fa6a1"), Color("7fa6a1"), 0.0, 0.35, 0.15, 0.0],
	Id.SIGNAL: [Color("4a4e4b"), Color("6f7672"), 0.0, 0.4, 0.3, 0.0],
	Id.EMBER: [Color("22262a"), Color("22262a"), 0.0, 0.9, 0.9, 0.0],
	Id.ORE: [Color("5d4537"), Color("5a4a40"), 0.25, 0.8, 0.65, 0.2],
	Id.SHADOW: [Color("22262a"), Color("22262a"), 0.0, 0.9, 0.8, 0.0],
	Id.SODIUM: [Color("e39b3b"), Color("e39b3b"), 0.0, 0.5, 0.5, 0.0],
	Id.CLOTH: [Color("5b5a50"), Color("5b5a50"), 0.0, 0.95, 0.95, 0.0],
	Id.SKIN: [Color("b98a6a"), Color("b98a6a"), 0.0, 0.7, 0.7, 0.0],
	Id.COVERALL: [Color("b9b29c"), Color("b9b29c"), 0.0, 0.9, 0.9, 0.0],
	Id.HOOD: [Color("34302e"), Color("34302e"), 0.0, 0.95, 0.95, 0.0],
	Id.SCARF: [Color("8e4a2a"), Color("8e4a2a"), 0.0, 0.9, 0.9, 0.0],
	# Acier qui sort du four : jamais rouillé.
	Id.NEW_STEEL: [Color("9aa19f"), Color("a7afac"), 0.55, 0.45, 0.34, 0.0],
	# Bois grisé par la pluie, et végétation maigre des villages : côté humain, jamais nettoyés par l'IA.
	Id.WOOD: [Color("6e6253"), Color("6e6253"), 0.0, 0.95, 0.95, 0.0],
	Id.LEAF: [Color("667052"), Color("667052"), 0.0, 0.95, 0.95, 0.0],
}


## Bâtiments et objets posés un par un.
static func make_object_material() -> ShaderMaterial:
	var material: ShaderMaterial = make(WEAR_SHADER)
	material.set_shader_parameter("signal_color", AI_SIGNAL)
	material.set_shader_parameter("sodium_color", SODIUM_LAMP)
	material.set_shader_parameter("ember_color", EMBER_GLOW)
	return material


## Objet hors de la carte d'emprise. `control` : 0, échappe à l'IA ; 1, tenu par elle.
static func make_fixed_material(control: float) -> ShaderMaterial:
	var material: ShaderMaterial = make_object_material()
	var pixel: Image = Image.create_empty(1, 1, false, Image.FORMAT_R8)
	pixel.set_pixel(0, 0, Color(control, 0.0, 0.0))
	material.set_shader_parameter("control_map", ImageTexture.create_from_image(pixel))
	return material


## Pièces répétées d'une cellule à l'autre : l'usure suit le monde.
static func make_tiled_material() -> ShaderMaterial:
	var material: ShaderMaterial = make_object_material()
	material.set_shader_parameter("whole_object", false)
	return material


static func make_ground_material() -> ShaderMaterial:
	return make(GROUND_SHADER)


## Matériau pour un shader qui inclut usure.gdshaderinc.
static func make(shader: Shader) -> ShaderMaterial:
	var base_colors: PackedColorArray = []
	var clean_colors: PackedColorArray = []
	var surfaces: PackedVector4Array = []
	for id: int in Id.values():
		var row: Array = TABLE[id]
		base_colors.append(row[0])
		clean_colors.append(row[1])
		surfaces.append(Vector4(row[2], row[3], row[4], row[5]))
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("base_colors", base_colors)
	material.set_shader_parameter("clean_colors", clean_colors)
	material.set_shader_parameter("surfaces", surfaces)
	material.set_shader_parameter("rust_color", RUST)
	material.set_shader_parameter("dust_color", DUST)
	material.set_shader_parameter("wear_noise", NOISE)
	return material


## UV d'une face de cette matière, pour les maillages construits par code.
static func get_uv(id: Id) -> Vector2:
	return Vector2(id + 0.5, 0.0)
