class_name Illustration
extends TextureRect
## Illustration peinte d'un écran ou d'un texte de l'histoire (assets/illustrations/).
## Un texte sans image s'affiche seul : les images peuvent arriver après les textes.

const FOLDER: String = "res://assets/illustrations"
const TITLE_SCREEN: String = "ecran_titre"
const FOLDERS: Dictionary[StringName, String] = {
	StoryEntry.JOURNAL: "journaux",
	StoryEntry.ENDING: "fins",
}
## Une fin s'affiche en bandeau 16:9 : le bas de l'image, sans détail utile, est coupé.
const ENDING_RATIO: float = 16.0 / 9.0


func _init(image: Texture2D) -> void:
	texture = image
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Image du texte `id`, ou null s'il n'en a pas.
static func find(type: StringName, id: StringName) -> Texture2D:
	if not FOLDERS.has(type):
		return null
	var path: String = "%s/%s/%s.png" % [FOLDER, FOLDERS[type], id]
	return load(path) if ResourceLoader.exists(path) else null


## Ajoute l'image d'un texte à un panneau, sur toute la largeur utile. Ne fait rien si le texte n'en a pas.
static func add_entry(parent: Control, entry: StoryEntry, width: float) -> void:
	var image: Texture2D = find(entry.type, entry.id)
	if image == null:
		return
	if entry.type == StoryEntry.ENDING:
		image = _crop_bottom(image, ENDING_RATIO)
	var picture: Illustration = Illustration.new(image)
	picture.custom_minimum_size = Vector2(width, roundf(width * image.get_height() / image.get_width()))
	parent.add_child(picture)


## Fond plein écran : l'image couvre toute la fenêtre, quelle que soit sa forme.
static func add_background(parent: Control, image_name: String) -> void:
	var picture: Illustration = Illustration.new(load("%s/%s.png" % [FOLDER, image_name]))
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(picture)


static func _crop_bottom(image: Texture2D, ratio: float) -> AtlasTexture:
	var part: AtlasTexture = AtlasTexture.new()
	part.atlas = image
	part.region = Rect2(0, 0, image.get_width(), minf(image.get_width() / ratio, image.get_height()))
	return part
