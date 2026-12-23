extends Control
## Carton entre deux chapitres. La carte suivante s'ouvre ici, quand plus aucune vue n'affiche l'ancienne.

const GAME_SCENE: String = "res://gameplay/proto/prototype.tscn"
const TITLE_SCENE: String = "res://gameplay/proto/proto_title.tscn"
const COLUMN_WIDTH: float = 760.0
const TITLE_FONT_SIZE: int = 60


func _ready() -> void:
	var is_open: bool = SimulationRunner.open_next_chapter()
	var column: VBoxContainer = ProtoUi.add_box(ProtoUi.add_screen(self, ProtoUi.SHADOW), 20)
	column.custom_minimum_size.x = COLUMN_WIDTH
	if not is_open:
		var reason: String = "\n".join(SimulationRunner.errors)
		ProtoUi.add_label(column, "Le chapitre suivant n'a pas pu s'ouvrir. Ta partie enregistrée est intacte.\n" + reason)
		ProtoUi.add_button(column, "Menu principal", _go.bind(TITLE_SCENE)).grab_focus()
		return
	ProtoUi.add_label(column, "Chapitre %d" % SimulationRunner.get_chapter())
	ProtoUi.add_label(column, SimulationRunner.get_chapter_title(), TITLE_FONT_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(column, "Ton usine reste en place et continue de produire. La carte s'agrandit autour d'elle, et ses nouveaux habitants se méfient encore.")
	ProtoUi.add_button(column, "Commencer", _go.bind(GAME_SCENE)).grab_focus()


func _go(scene: String) -> void:
	get_tree().change_scene_to_file(scene)
