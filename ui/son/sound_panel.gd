class_name SoundPanel
extends VBoxContainer
## Un curseur de volume par groupe de sons. Le changement s'entend tout de suite et se garde d'une partie à l'autre.

const LABELS: Dictionary[StringName, String] = {
	&"Musique": "Musique",
	&"Effets": "Machines et alertes",
	&"Ambiance": "Ambiance",
	&"Interface": "Boutons",
}
const LABEL_WIDTH: float = 190.0
const ROW_HEIGHT: float = 34.0
const RAIL_HEIGHT: float = 4.0
const GRABBER_SIZE: Vector2i = Vector2i(10, 22)
const OFF_TEXT: String = "coupé"
const VALUE_WIDTH: float = 64.0
## Son joué quand on règle un groupe : on règle à l'oreille, pas au chiffre.
const SAMPLES: Dictionary[StringName, StringName] = {&"Effets": &"pose_machine", &"Interface": &"ui_clic"}


func _init() -> void:
	add_theme_constant_override("separation", 6)
	for bus: StringName in Sounds.BUSES:
		_add_row(bus)


func _add_row(bus: StringName) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	ProtoUi.add_label(row, LABELS[bus]).custom_minimum_size.x = LABEL_WIDTH
	var slider: HSlider = HSlider.new()
	slider.name = String(bus)
	slider.max_value = Sounds.VOLUME_STEPS
	slider.step = 1.0
	slider.value = Sounds.get_volume(bus)
	slider.tooltip_text = LABELS[bus]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dress(slider)
	row.add_child(slider)
	var value: Label = ProtoUi.add_label(row, _describe(slider.value))
	value.custom_minimum_size.x = VALUE_WIDTH
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(steps: float) -> void:
		Sounds.set_volume(bus, int(steps))
		value.text = _describe(steps)
		if SAMPLES.has(bus):
			Sounds.play(SAMPLES[bus], bus))


func _describe(steps: float) -> String:
	return OFF_TEXT if steps <= 0.0 else "%d" % int(steps)


func _dress(slider: HSlider) -> void:
	slider.add_theme_stylebox_override("slider", _make_rail(Color(1, 1, 1, 0.16)))
	slider.add_theme_stylebox_override("grabber_area", _make_rail(ProtoUi.FOG))
	slider.add_theme_stylebox_override("grabber_area_highlight", _make_rail(ProtoUi.AI_SIGNAL))
	slider.add_theme_icon_override("grabber", _make_grabber(ProtoUi.FOG))
	slider.add_theme_icon_override("grabber_highlight", _make_grabber(ProtoUi.AI_SIGNAL))


func _make_rail(color: Color) -> StyleBoxFlat:
	var rail: StyleBoxFlat = StyleBoxFlat.new()
	rail.bg_color = color
	rail.content_margin_top = RAIL_HEIGHT / 2.0
	rail.content_margin_bottom = RAIL_HEIGHT / 2.0
	return rail


func _make_grabber(color: Color) -> ImageTexture:
	var image: Image = Image.create_empty(GRABBER_SIZE.x, GRABBER_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
