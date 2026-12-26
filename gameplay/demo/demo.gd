class_name Demo
extends RefCounted
## Version démo : le premier chapitre et l'essai de la région, avec leurs propres sauvegardes.
## Le préréglage d'export « Demo » l'active ; depuis l'éditeur, lancer avec « -- --as-demo ».

const FEATURE: String = "demo"
## Partie préparée sur la carte de la région : la démo montre les trains sans tout construire d'abord.
const REGION_PATH: String = "res://data/demo_region.json"
const REGION_MAP: StringName = &"region"
const ARGUMENT: String = "--as-demo"


static func is_requested() -> bool:
	return OS.has_feature(FEATURE) or ARGUMENT in OS.get_cmdline_user_args()
