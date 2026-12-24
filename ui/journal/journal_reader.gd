class_name JournalReader
extends Control
## Un journal en plein écran : l'illustration et la feuille arrivent, puis un trait de lumière froide déchiffre l'écriture.
## Clic, Espace ou Échap : finit la lecture, puis referme.

signal closed

const VEIL: Color = Color(0.045, 0.052, 0.058, 0.955)
const BACKDROP_LEVEL: float = 0.2
const PHOTO_WIDTH: float = 1010.0
const PHOTO_BORDER: float = 16.0
const PHOTO_TILT: float = -1.4
const PAGE_TEAR: float = 5.0
const PAGE_WIDTH: float = 660.0
const PAGE_MARGIN: Vector2 = Vector2(62, 58)
const PAGE_HEIGHT: float = 430.0
## La feuille mord un peu sur l'illustration.
const OVERLAP: float = 44.0
## Débord du dessin de la feuille, pour son ombre et son bord déchiré.
const PAPER_BLEED: float = 48.0
const TITLE_SIZE: int = 40
const TEXT_SIZE: int = 30
const LINE_SPACING: int = 9
const FOOTER_SIZE: int = 20
const FOOTER_GAP: float = 58.0
## Une feuille seule est plus étroite que la ligne du bas.
const FOOTER_WIDTH: float = 900.0
const SCAN_REACH: float = 26.0
const SCAN_OVERHANG: float = 40.0

const VEIL_SECONDS: float = 0.3
const PHOTO_START: float = 0.08
const PAGE_START: float = 0.22
const SLIDE_SECONDS: float = 0.6
const PHOTO_SLIDE: Vector2 = Vector2(-160, 30)
const PAGE_SLIDE: Vector2 = Vector2(60, 240)
const PAGE_TURN: float = 5.0
const SCAN_START: float = 0.95
const SCAN_SECONDS: float = 1.5
const END: float = SCAN_START + SCAN_SECONDS
const FOOTER_SECONDS: float = 0.3
const LEAVE_SECONDS: float = 0.22

const READING_TEXT: String = "Je déchiffre."
const PAPER: Shader = preload("res://ui/journal/paper.gdshader")
const SCAN: Shader = preload("res://ui/journal/scan.gdshader")

var time: float = 0.0

var _backdrop: Control
var _photo: Control = null
var _page: Control = Control.new()
var _typed: Control = Control.new()
var _ink: Control = Control.new()
var _ink_content: Control = Control.new()
var _column: VBoxContainer
var _scan: ColorRect
var _status: Label
var _hint: Control
var _status_text: String
var _photo_place: Vector2
var _page_place: Vector2
var _is_leaving: bool = false


## `status` : ce que l'IA note une fois la lecture finie.
func setup(journal: StoryEntry, status: String) -> void:
	_status_text = status
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var image: Texture2D = Illustration.find(journal.type, journal.id)
	_add_backdrop(image)
	if image != null:
		_add_photo(image)
	_add_page(journal)
	_add_footer()
	resized.connect(_place)
	_place()
	show_at(0.0)


func _process(delta: float) -> void:
	if not _is_leaving:
		show_at(time + delta)


func _input(event: InputEvent) -> void:
	if _is_leaving or not (event.is_action_pressed(&"build_place") or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"cancel_tool")):
		return
	get_viewport().set_input_as_handled()
	if time < END:
		show_at(END)
	else:
		closed.emit()


## Tout l'écran à un instant donné.
func show_at(moment: float) -> void:
	time = moment
	_backdrop.modulate.a = clampf(moment / VEIL_SECONDS, 0.0, 1.0)
	if _photo != null:
		var arrival: float = _ease(moment - PHOTO_START)
		_photo.position = _photo_place + PHOTO_SLIDE * (1.0 - arrival)
		_photo.rotation_degrees = PHOTO_TILT * (2.0 - arrival)
		_photo.modulate.a = clampf((moment - PHOTO_START) / VEIL_SECONDS, 0.0, 1.0)
	var landing: float = _ease(moment - PAGE_START)
	_page.position = _page_place + PAGE_SLIDE * (1.0 - landing)
	_page.rotation_degrees = PAGE_TURN * (1.0 - landing)
	_page.modulate.a = clampf((moment - PAGE_START) / VEIL_SECONDS, 0.0, 1.0)
	_show_scan(smoothstep(0.0, 1.0, (moment - SCAN_START) / SCAN_SECONDS))
	var is_done: bool = moment >= END
	_status.text = _status_text if is_done else READING_TEXT
	_status.modulate.a = clampf((moment - (END if is_done else SCAN_START)) / FOOTER_SECONDS, 0.0, 1.0)
	_hint.modulate.a = clampf((moment - END) / FOOTER_SECONDS, 0.0, 1.0)


## Referme en fondu, puis se supprime. Le jeu reprend sans attendre.
func leave() -> void:
	_is_leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, LEAVE_SECONDS)
	tween.tween_property(_page, "position:y", _page.position.y - 60.0, LEAVE_SECONDS)
	tween.chain().tween_callback(queue_free)


func _show_scan(progress: float) -> void:
	var height: float = _page.size.y * progress
	_typed.size = Vector2(_page.size.x, height)
	_ink.position.y = height
	_ink.size = Vector2(_page.size.x, _page.size.y - height)
	_ink_content.position.y = -height
	_scan.position.y = height - SCAN_REACH
	_scan.visible = progress > 0.0 and progress < 1.0
	_scan.modulate.a = clampf(minf(progress, 1.0 - progress) * 12.0, 0.0, 1.0)


static func _ease(moment: float) -> float:
	var done: float = clampf(moment / SLIDE_SECONDS, 0.0, 1.0)
	return 1.0 - pow(1.0 - done, 4.0)


# --- Construction ---

func _add_backdrop(image: Texture2D) -> void:
	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	var veil: ColorRect = ColorRect.new()
	veil.color = VEIL
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(veil)
	if image == null:
		return
	var echo: Illustration = Illustration.new(image)
	echo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	echo.modulate = Color(1, 1, 1, BACKDROP_LEVEL)
	echo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(echo)


func _add_photo(image: Texture2D) -> void:
	_photo = Control.new()
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.size = Vector2(PHOTO_WIDTH, roundf((PHOTO_WIDTH - 2.0 * PHOTO_BORDER) * image.get_height() / image.get_width()) + 2.0 * PHOTO_BORDER)
	_photo.pivot_offset = _photo.size / 2.0
	add_child(_photo)
	var paper: ShaderMaterial = _add_paper(_photo, 0.0)
	paper.set_shader_parameter("picture", image)
	paper.set_shader_parameter("picture_border", PHOTO_BORDER)


func _add_page(journal: StoryEntry) -> void:
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	for part: Control in [_typed, _ink]:
		part.clip_contents = true
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column = _add_column(_typed)
	_add_ink_label(_column, journal.title, TITLE_SIZE).add_theme_font_override("font", UiPalette.TITLE_FONT)
	_add_ink_label(_column, journal.text, TEXT_SIZE).add_theme_constant_override("line_spacing", LINE_SPACING)
	_column.size.x = PAGE_WIDTH - 2.0 * PAGE_MARGIN.x
	_page.size = Vector2(PAGE_WIDTH, maxf(PAGE_HEIGHT, _measure_text() + 2.0 * PAGE_MARGIN.y))
	_page.pivot_offset = _page.size / 2.0
	_add_paper(_page, PAGE_TEAR)
	_page.add_child(_typed)
	_page.add_child(_ink)
	_ink.add_child(_ink_content)
	_add_handwriting.call_deferred()
	_add_scan()


# Hauteur du titre et du texte une fois coupés à la largeur de la feuille, sans attendre la mise en page.
func _measure_text() -> float:
	var height: float = 0.0
	for label: Label in _column.get_children():
		var font: Font = label.get_theme_font("font")
		var font_size: int = label.get_theme_font_size("font_size")
		var text_height: float = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, _column.size.x, font_size).y
		height += text_height + roundf(text_height / font.get_height(font_size)) * label.get_theme_constant("line_spacing")
	return height + _column.get_theme_constant("separation") * (_column.get_child_count() - 1)


# Après la mise en page : l'écriture suit les lignes du vrai texte.
func _add_handwriting() -> void:
	for label: Node in _column.get_children():
		var writing: Handwriting = Handwriting.new(label as Label)
		writing.position = _column.position + (label as Label).position
		_ink_content.add_child(writing)


func _add_column(parent: Control) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.position = PAGE_MARGIN
	column.add_theme_constant_override("separation", 22)
	parent.add_child(column)
	return column


func _add_ink_label(parent: Control, text: String, font_size: int) -> Label:
	var label: Label = UiPalette.add_label(parent, text, font_size, UiPalette.SHADOW)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _add_paper(parent: Control, tear: float) -> ShaderMaterial:
	var paper: ColorRect = ColorRect.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.position = -Vector2.ONE * PAPER_BLEED
	paper.size = parent.size + 2.0 * Vector2.ONE * PAPER_BLEED
	var material_used: ShaderMaterial = ShaderMaterial.new()
	material_used.shader = PAPER
	material_used.set_shader_parameter("rect_size", paper.size)
	material_used.set_shader_parameter("margin", PAPER_BLEED)
	material_used.set_shader_parameter("tear", tear)
	material_used.set_shader_parameter("noise", FactoryMaterials.NOISE)
	paper.material = material_used
	parent.add_child(paper)
	return material_used


# Trait de lumière froide, avec un halo court : seule lueur de l'IA sur la feuille.
func _add_scan() -> void:
	_scan = ColorRect.new()
	_scan.color = UiPalette.AI_SIGNAL
	_scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scan.position.x = -SCAN_OVERHANG
	_scan.size = Vector2(PAGE_WIDTH + 2.0 * SCAN_OVERHANG, 2.0 * SCAN_REACH)
	var material_used: ShaderMaterial = ShaderMaterial.new()
	material_used.shader = SCAN
	_scan.material = material_used
	_page.add_child(_scan)


func _add_footer() -> void:
	_status = Label.new()
	_status.theme_type_variation = &"AiVoice"
	_status.add_theme_font_size_override("font_size", FOOTER_SIZE)
	add_child(_status)
	_hint = KeyHint.add_keys(self, "Espace", "refermer")


func _place() -> void:
	var middle: Vector2 = size / 2.0
	_page_place = middle - _page.size / 2.0
	if _photo != null:
		var width: float = _photo.size.x + _page.size.x - OVERLAP
		_photo_place = Vector2(middle.x - width / 2.0, middle.y - _photo.size.y / 2.0)
		_page_place.x = _photo_place.x + _photo.size.x - OVERLAP
	var bottom: float = maxf(_page.size.y, _photo.size.y if _photo != null else 0.0) / 2.0
	var half_width: float = maxf(FOOTER_WIDTH / 2.0, _page_place.x + _page.size.x - middle.x)
	_status.position = Vector2(middle.x - half_width, middle.y + bottom + FOOTER_GAP)
	_hint.position = Vector2(middle.x + half_width - _hint.get_combined_minimum_size().x, _status.position.y - 4.0)
	show_at(time)
