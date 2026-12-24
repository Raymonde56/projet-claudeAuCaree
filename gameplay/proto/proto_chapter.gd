extends Control
## Passage d'un chapitre au suivant. La carte suivante s'ouvre ici, quand plus aucune vue n'affiche l'ancienne, puis le jeu
## reprend par la cinématique (visuels/cinematique/). Cet écran ne reste affiché que si l'ouverture a échoué.

const GAME_SCENE: PackedScene = preload("res://gameplay/proto/prototype.tscn")
const TITLE_SCENE: String = "res://gameplay/proto/proto_title.tscn"
const COLUMN_WIDTH: float = 760.0
const LEAVE_SECONDS: float = 0.6


func _ready() -> void:
	var is_open: bool = SimulationRunner.open_next_chapter()
	var center: CenterContainer = ProtoUi.add_screen(self, ProtoUi.SHADOW)
	if is_open:
		_open_game.call_deferred()
		return
	var column: VBoxContainer = ProtoUi.add_box(center, 20)
	column.custom_minimum_size.x = COLUMN_WIDTH
	var reason: String = "\n".join(SimulationRunner.errors)
	ProtoUi.add_label(column, "Le chapitre suivant n'a pas pu s'ouvrir. La partie enregistrée est intacte.\n" + reason)
	ProtoUi.add_button(column, "Menu principal", _open_title).grab_focus()


func _open_title() -> void:
	SceneTransition.leave(get_tree().change_scene_to_file.bind(TITLE_SCENE), LEAVE_SECONDS)


func _open_game() -> void:
	var game: Node = GAME_SCENE.instantiate()
	game.set("plays_intro", true)
	get_tree().change_scene_to_node(game)
