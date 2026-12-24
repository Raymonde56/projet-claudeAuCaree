class_name HelpPanel
extends PanelContainer
## Toutes les commandes, à la demande.

const TITLE_SIZE: int = 24
## Titre de colonne -> [action, texte].
const COLUMNS: Dictionary[String, Array] = {
	"Construire": [
		[&"build_menu", "choisir un bâtiment"],
		[&"build_place", "construire, réparer"],
		[&"build_remove", "ranger l'outil"],
		[&"demolish", "démonter, clic tenu"],
		[&"build_rotate", "tourner"],
		[&"build_switch", "aiguillage suivant"],
		[&"switch_size", "double ou triple"],
		[&"toggle_operator", "ouvrier ou robot"],
		[&"adjust_building", "régler un bloc"],
		[&"accept_order", "accepter une commande"],
		[&"other_order", "autre commande"],
		[&"cancel_tool", "ranger l'outil, menu"],
	],
	"Regarder": [
		[&"toggle_network_view", "vue réseau"],
		[&"toggle_production", "production, défis"],
		[&"camera_focus", "approcher un bâtiment"],
		[&"camera_drag_orbit", "tourner la vue"],
		[&"camera_zoom_in", "zoom"],
		[&"toggle_pause", "pause"],
		[&"cycle_speed", "vitesse"],
	],
}
const SANDBOX_TITLE: String = "Salle d'essai"
const SANDBOX: Array[Array] = [
	[&"debug_saboteur", "saboteur"],
	[&"debug_destroyer", "saboteur armé"],
	[&"debug_blackout", "coupure de courant"],
	[&"debug_technician", "technicien"],
	[&"debug_militia", "milice"],
	[&"debug_offensive", "offensive"],
]


func setup(mode: GameHud.Mode) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiPalette.make_plate(Color.TRANSPARENT, Vector2(24, 18)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 48)
	add_child(row)
	for title: String in COLUMNS:
		var column: VBoxContainer = _add_column(row, title, COLUMNS[title])
		if title == "Regarder":
			var moves: PackedStringArray = []
			for action: StringName in [&"camera_forward", &"camera_left", &"camera_back", &"camera_right"]:
				moves.append(UiTexts.get_key(action))
			KeyHint.add_keys(column, " ".join(moves), "se déplacer")
	if mode == GameHud.Mode.SANDBOX:
		_add_column(row, SANDBOX_TITLE, SANDBOX)
	elif mode == GameHud.Mode.STORY:
		_add_column(row, "Se souvenir", [[&"open_memory", "mémoire de l'IA"]])


func _add_column(row: HBoxContainer, title: String, lines: Array) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	row.add_child(column)
	UiPalette.add_title(column, title, TITLE_SIZE)
	for line: Array in lines:
		KeyHint.add_to(column, line[0], line[1])
	return column
