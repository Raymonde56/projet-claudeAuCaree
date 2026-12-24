class_name TruckTrial
extends RefCounted
## Essai du chapitre 1 avec les camions (Issue #105) : une carte et des objectifs à part, avec sa propre sauvegarde.
## Lancer avec « -- --essai-camions ». L'histoire normale ne change pas.

const ARGUMENT: String = "--essai-camions"
const CHAPTERS_PATH: String = "res://data/chapters_trucks.json"


static func is_requested() -> bool:
	return ARGUMENT in OS.get_cmdline_user_args()
