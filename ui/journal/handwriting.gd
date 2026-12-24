class_name Handwriting
extends Control
## Écriture illisible, à la place d'un texte que l'IA n'a pas encore déchiffré. Suit les lignes de l'étiquette imitée.

const INK: Color = Color(UiPalette.SHADOW, 0.72)
const STEP: float = 2.5
const WIDTH: float = 1.7
const WORD: Vector2 = Vector2(34, 110)
const GAP: float = 13.0
## Hauteur des lettres, en part de la hauteur d'une ligne.
const HEIGHT: float = 0.17

var _label: Label


func _init(label: Label) -> void:
	_label = label
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = hash(_label.text)
	var line_height: float = _label.size.y / maxi(_label.get_line_count(), 1)
	var characters: int = 0
	for line: int in _label.get_line_count():
		var width: float = _get_line_width(characters)
		characters += _get_line_length(characters)
		var x: float = 0.0
		while x < width:
			var word: float = minf(dice.randf_range(WORD.x, WORD.y), width - x)
			if word > STEP * 3.0:
				_draw_word(Vector2(x, (line + 0.58) * line_height), word, line_height * HEIGHT, dice)
			x += word + GAP


# Une boucle par lettre, avec parfois une hampe : assez pour ressembler à des mots, jamais à des lettres.
func _draw_word(start: Vector2, width: float, height: float, dice: RandomNumberGenerator) -> void:
	var points: PackedVector2Array = []
	var phase: float = dice.randf() * TAU
	var tall: float = 1.0
	for i: int in floori(width / STEP):
		if i % 5 == 0:
			tall = 2.1 if dice.randf() < 0.22 else dice.randf_range(0.65, 1.1)
		var swing: float = sin(phase + i * 1.15)
		points.append(start + Vector2(i * STEP + 1.6 * cos(phase + i * 1.15), -height * swing * (tall if swing > 0.0 else 0.8)))
	if points.size() > 1:
		draw_polyline(points, INK, WIDTH, true)


# Ligne affichée qui commence au caractère `first` : le paragraphe suivant, ou la ligne coupée par la largeur.
func _get_line_length(first: int) -> int:
	var top: float = _label.get_character_bounds(first).position.y
	var length: int = 0
	while first + length < _label.text.length():
		var bounds: Rect2 = _label.get_character_bounds(first + length)
		if bounds.has_area() and bounds.position.y > top + 1.0:
			break
		length += 1
	return length


func _get_line_width(first: int) -> float:
	var width: float = 0.0
	for i: int in range(first, first + _get_line_length(first)):
		width = maxf(width, _label.get_character_bounds(i).end.x)
	return width
