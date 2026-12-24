class_name QualityLevel
extends RefCounted
## Un palier de qualité d'image. Les paliers vont du plus beau au plus léger (GraphicsQuality.LEVELS).

var title: String
## Lignes calculées pour la scène 3D au plus : au-delà, l'image est agrandie. L'interface reste toujours nette. 0 : aucune limite.
var max_lines: int
## Ombre de contact dans les creux.
var ssao: bool
var glow: bool
## Côté de la carte des ombres, en pixels.
var shadow_size: int
var shadow_filter: RenderingServer.ShadowQuality
## Écart toléré, en pixels, avant de prendre un maillage allégé. Compte aussi pour les ombres.
var lod_pixels: float
## Réservé au couloir de l'écran titre, seule scène à s'en servir : halos des lampes dans la brume, reflets du sol, ombres des lampes.
var lamp_effects: bool
## Lissage des bords du couloir, plein de lignes fines et lumineuses.
var corridor_msaa: Viewport.MSAA


func _init(level_title: String, lines: int, has_ssao: bool, has_glow: bool, size: int, filter: RenderingServer.ShadowQuality, pixels: float,
		has_lamp_effects: bool, msaa: Viewport.MSAA) -> void:
	title = level_title
	max_lines = lines
	ssao = has_ssao
	glow = has_glow
	shadow_size = size
	shadow_filter = filter
	lod_pixels = pixels
	lamp_effects = has_lamp_effects
	corridor_msaa = msaa


## Part de la définition de la fenêtre à calculer pour la scène 3D.
func get_scale(window_lines: int) -> float:
	return 1.0 if max_lines == 0 or window_lines <= max_lines else float(max_lines) / window_lines
