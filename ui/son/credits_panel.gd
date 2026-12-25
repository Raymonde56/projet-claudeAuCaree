class_name CreditsPanel
extends ScrollContainer
## Auteurs des sons, des musiques et des polices, lus dans `data/credits.json`. Les licences CC BY et MIT l'exigent.
## Le fichier est écrit par `assets/audio/source/credits.py` : ne pas le modifier à la main.

const PATH: String = "res://data/credits.json"
const HEIGHT: float = 420.0
const SCROLL_STEP: int = 60
const ENTRY_GAP: int = 4
const LINK_OPACITY: float = 0.75
const ENGINE_TITLE: String = "Moteur"


func _init() -> void:
	custom_minimum_size.y = HEIGHT
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list: VBoxContainer = ProtoUi.add_box(self, ENTRY_GAP)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for section: Dictionary in load_sections():
		_add_heading(list, section["title"], section["note"])
		for entry: Dictionary in section["entries"]:
			ProtoUi.add_label(list, entry["name"])
			_add_detail(list, "\n".join(PackedStringArray(entry["links"])))
	_add_heading(list, ENGINE_TITLE, "Godot Engine, https://godotengine.org")
	_add_detail(list, Engine.get_license_text())


## Les flèches font défiler la page : le bouton « Retour » garde le focus.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_down", true):
		scroll_vertical += SCROLL_STEP
	elif event.is_action_pressed(&"ui_up", true):
		scroll_vertical -= SCROLL_STEP


static func load_sections() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return data["sections"] if data is Dictionary else []


func _add_heading(list: VBoxContainer, title: String, note: String) -> void:
	ProtoUi.add_label(list, title, ProtoUi.TEXT_SIZE, ProtoUi.AI_SIGNAL)
	_add_detail(list, note)


func _add_detail(list: VBoxContainer, text: String) -> void:
	ProtoUi.add_label(list, text + "\n").modulate.a = LINK_OPACITY
