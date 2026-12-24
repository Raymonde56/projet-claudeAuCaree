class_name Demo
extends RefCounted
## Version démo : le premier chapitre seul, avec sa propre sauvegarde.
## Le préréglage d'export « Demo » l'active ; depuis l'éditeur, lancer avec « -- --as-demo ».

const FEATURE: String = "demo"
const ARGUMENT: String = "--as-demo"


static func is_requested() -> bool:
	return OS.has_feature(FEATURE) or ARGUMENT in OS.get_cmdline_user_args()
