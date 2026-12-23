class_name UiPalette
extends RefCounted
## Couleurs et plaques communes de l'interface (CLAUDE.md §2).
## Blanc froid : l'IA. Sodium : les humains et ce qui réclame l'attention, toujours avec une forme en plus.

const SHADOW: Color = Color("22262a")
const FOG: Color = Color("b9bdb8")
const AI_SIGNAL: Color = Color("e8f1ea")
const SODIUM: Color = Color("e39b3b")
const RUST: Color = Color("8e4a2a")
const GLASS: Color = Color("7fa6a1")
const STEEL: Color = Color("747a7a")
const PLATE: Color = Color(0.105, 0.118, 0.13, 0.93)
const PLATE_EDGE: Color = Color(0.455, 0.478, 0.478, 0.45)
const EDGE_WIDTH: int = 3
const SMALL_SIZE: int = 16
const TITLE_FONT: FontFile = preload("res://assets/polices/barlow_condensed_semibold.ttf")


## Plaque sombre à bord d'acier. `accent` : liseré de gauche, transparent pour aucun.
static func make_plate(accent: Color = Color.TRANSPARENT, margin: Vector2 = Vector2(16, 10)) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PLATE
	style.content_margin_left = margin.x
	style.content_margin_right = margin.x
	style.content_margin_top = margin.y
	style.content_margin_bottom = margin.y
	style.border_color = PLATE_EDGE if accent.a == 0.0 else accent
	if accent.a == 0.0:
		style.border_width_bottom = 1
	else:
		style.border_width_left = EDGE_WIDTH
	return style


static func make_panel(style: StyleBox) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func add_label(parent: Node, text: String = "", size: int = 20, color: Color = FOG) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


## Chiffre ou nom, en Barlow Condensed.
static func add_title(parent: Node, text: String = "", size: int = 30) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = &"PlateTitle"
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label


static func add_icon(parent: Node, id: StringName, side: float) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.texture = get_icon(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = Vector2.ONE * side
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon


## Icônes photographiées sur les modèles du jeu par ui/outils/render_icons.tscn.
## Un bâtiment sans modèle a un dessin provisoire en .svg ; la photo passe devant dès qu'elle existe.
static func get_icon(id: StringName) -> Texture2D:
	var photo: String = "res://ui/icones/%s.png" % id
	return load(photo if ResourceLoader.exists(photo) else "res://ui/icones/%s.svg" % id)
