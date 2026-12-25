class_name UiTexts
extends RefCounted
## Noms, explications et raisons affichés par l'interface.

static var _glued: RegEx = null

const NAMES: Dictionary[StringName, String] = {
	&"extractor": "Extracteur",
	&"smelter": "Fonderie",
	&"conveyor": "Convoyeur",
	&"delivery": "Point de livraison",
	&"relay": "Relais",
	&"mast": "Mât haute tension",
	&"generator": "Générateur",
	&"core": "Mon noyau",
	&"cable": "Câble",
	&"floodlight": "Projecteur",
	&"counter": "Compteur",
	&"timer": "Minuterie",
	&"gate": "Porte",
	&"merger_2": "Fusionneur double",
	&"merger_3": "Fusionneur triple",
	&"splitter_2": "Répartiteur double",
	&"splitter_3": "Répartiteur triple",
	&"sort_merger_2": "Fusionneur trieur double",
	&"sort_merger_3": "Fusionneur trieur triple",
	&"sort_splitter_2": "Répartiteur trieur double",
	&"sort_splitter_3": "Répartiteur trieur triple",
	&"sort_rest": "tout le reste",
	&"sort_closed": "fermé",
	&"demolish": "Démonter",
	&"drill": "Foreuse",
	&"assembler": "Assembleur",
	&"workshop": "Atelier",
	&"wire_mill": "Tréfileuse",
	&"winder": "Bobineuse",
	&"arm_line": "Chaîne de bras",
	&"sand_pit": "Sablière",
	&"glass_furnace": "Four à verre",
	&"dock": "Quai de camions",
	&"station": "Gare",
	&"house": "Maison",
	&"hall": "Maison du syndicat",
	&"market": "Marché du village",
	&"water_tower": "Château d'eau",
	&"school": "École d'apprentissage",
	&"turbine_hall": "Halle des turbines",
	&"hospital": "Hôpital de la ville",
	&"glasshouse": "Verrière",
	&"refuge": "Refuge des familles",
	&"barracks": "Caserne de la milice",
	&"dam": "Centrale du barrage",
	&"office": "Bureau d'études",
	&"pylon": "Pylône",
	&"metal": "métal",
	&"plate": "plaques",
	&"silicon": "silicium",
	&"circuit": "circuits",
	&"module": "modules",
	&"wire": "fil",
	&"motor": "moteurs",
	&"arm": "bras",
	&"sand": "sable",
	&"glass": "verres",
}
## Fin d'identifiant -> taille d'une pièce qui existe en double et en triple.
const SIZE_NAMES: Dictionary[String, String] = {"_2": "double", "_3": "triple"}
const DESCRIPTIONS: Dictionary[StringName, String] = {
	&"extractor": "Tire le métal d'un gisement.",
	&"smelter": "Fond le métal en plaques.",
	&"drill": "Tire le silicium des pierres pâles.",
	&"assembler": "Assemble une plaque et un silicium en circuit.",
	&"workshop": "Monte un circuit et une plaque en module. Ouvriers seulement.",
	&"wire_mill": "Étire un métal en deux fils.",
	&"winder": "Enroule trois fils autour d'une plaque : un moteur.",
	&"arm_line": "Monte deux moteurs et un circuit en bras robotisé. Chaque bras livré inquiète.",
	&"sand_pit": "Tire le sable clair du village des verriers.",
	&"glass_furnace": "Fond deux sables en un verre. Tenu par un robot, il prive deux familles de travail.",
	&"dock": "Se pose au bord d'une route. Deux quais reliés font une ligne de camions.",
	&"station": "Se pose le long de la voie ferrée. Deux gares reliées font une ligne de train : peu de trajets, d'énormes charges.",
	&"conveyor": "Porte les items. Clic maintenu pour tracer une ligne.",
	&"gate": "Se pose sur un convoyeur. Ferme ou dévie sur un signal.",
	&"merger_2": "Réunit deux tapis en un seul.",
	&"merger_3": "Réunit trois tapis en un seul.",
	&"splitter_2": "Partage un tapis entre deux sorties.",
	&"splitter_3": "Partage un tapis entre trois sorties.",
	&"sort_merger_2": "Réunit deux tapis, et trie ce qui entre de chaque côté.",
	&"sort_merger_3": "Réunit trois tapis, et trie ce qui entre de chaque côté.",
	&"sort_splitter_2": "Envoie chaque ressource vers la sortie choisie, à gauche ou à droite.",
	&"sort_splitter_3": "Envoie chaque ressource vers la sortie choisie, parmi trois.",
	&"demolish": "Clic maintenu sur une pièce pour la démonter.",
	&"counter": "Envoie un signal quand assez d'items attendent.",
	&"timer": "Envoie un signal à intervalle régulier.",
	&"cable": "Relie deux bâtiments, répare un câble coupé.",
	&"relay": "Étend la portée de mon réseau.",
	&"mast": "Se relie à un autre mât de très loin, et au reste comme un relais.",
	&"generator": "Fournit de l'énergie, même pendant une coupure.",
	&"floodlight": "Fait fuir les saboteurs. Ils en parleront.",
	&"pylon": "Repousse la milice à portée. Chaque décharge inquiète la ville.",
}
const REASONS: Dictionary[StringName, String] = {
	&"valid": "",
	&"out_of_zone": "Hors de la zone",
	&"occupied": "Emplacement occupé",
	&"on_road": "La route doit rester libre",
	&"outside_site": "Ici, seul le réseau se construit : les machines restent à l'usine ou à la carrière",
	&"no_road": "Un quai se pose au bord d'une route",
	&"on_rail": "La voie ferrée doit rester libre",
	&"no_rail": "Une gare se pose le long de la voie ferrée, au sud du site",
	&"station_near": "Trop près d'une autre gare : un train entier doit tenir devant chacune",
	&"no_deposit": "À placer sur le bon gisement (pierres brunes : extracteur, pierres pâles : foreuse, sable clair : sablière)",
	&"too_expensive": "Pas assez de crédits",
	&"unlinked": "Hors de portée du réseau : il faut un relais plus près",
	&"not_a_node": "Ce bâtiment ne se branche pas au réseau",
	&"no_relay": "Un câble part toujours de mon noyau ou d'un relais",
	&"too_far": "Trop loin pour un seul câble",
	&"full": "Plus de branchement libre",
	&"already_linked": "Déjà reliés",
	&"locked": "Pas encore débloqué",
	&"not_a_dock": "Choisir un autre quai",
	&"dock_busy": "Ce quai a déjà sa ligne",
	&"mixed_docks": "Un quai de camions et une gare ne se relient pas",
	&"no_track": "Aucune voie ne relie ces deux gares",
	&"stations_too_close": "Ces deux gares sont trop proches pour un train",
	&"no_route": "Aucune route ne relie ces deux quais",
	&"too_close": "Ces deux quais sont trop proches pour un camion",
}
const MOUSE_NAMES: Dictionary[MouseButton, String] = {
	MOUSE_BUTTON_LEFT: "Clic gauche",
	MOUSE_BUTTON_RIGHT: "Clic droit",
	MOUSE_BUTTON_MIDDLE: "Clic du milieu",
	MOUSE_BUTTON_WHEEL_UP: "Molette",
	MOUSE_BUTTON_WHEEL_DOWN: "Molette",
	MOUSE_BUTTON_XBUTTON1: "Souris 4",
	MOUSE_BUTTON_XBUTTON2: "Souris 5",
}
const KEY_NAMES: Dictionary[Key, String] = {
	KEY_SPACE: "Espace",
	KEY_ESCAPE: "Échap",
	KEY_DELETE: "Suppr",
	KEY_PAGEUP: "Page haut",
	KEY_PAGEDOWN: "Page bas",
	KEY_CTRL: "Ctrl",
	KEY_COMMA: ",",
	KEY_SEMICOLON: ";",
	KEY_PERIOD: ".",
	KEY_COLON: ":",
	KEY_EXCLAM: "!",
}


## Nom de la commande telle qu'elle est réglée, sur le clavier de la personne (QWERTZ, AZERTY…).
static func get_key(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			return MOUSE_NAMES.get((event as InputEventMouseButton).button_index, "Souris")
		var key: InputEventKey = event as InputEventKey
		if key == null:
			continue
		var label: Key = key.physical_keycode
		if DisplayServer.get_name() != "headless":
			label = DisplayServer.keyboard_get_label_from_physical(key.physical_keycode)
		return KEY_NAMES.get(label, OS.get_keycode_string(label))
	return "?"


## Garde sur la même ligne un nombre et son unité, une fraction, et la ponctuation double avec le mot d'avant.
static func keep_units(text: String) -> String:
	if _glued == null:
		_glued = RegEx.create_from_string("(?<=\\d) (?=(?:s|%|crédits?|unités?)(?![\\p{L}\\d]))|(?<=\\d) (?=[/×])|(?<=[/×]) (?=\\S)| (?=[:;?!»%])|(?<=«) ")
	return _glued.sub(text, "\u00a0", true)


## 12400 -> « 12 400 », avec une espace insécable.
static func format_number(value: int) -> String:
	var digits: String = str(absi(value))
	for place: int in range(digits.length() - 3, 0, -3):
		digits = digits.insert(place, "\u00a0")
	return "-" + digits if value < 0 else digits


## Ce qu'un grand chantier change une fois en service.
const WORK_EFFECTS: Dictionary[StringName, String] = {
	&"water_tower": "les maisons éclairées sont plus calmes, mais une panne coupe aussi l'eau.",
	&"school": "les ouvriers travaillent 25 % plus vite, mais leurs grèves durent deux fois plus.",
	&"turbine_hall": "la centrale donne moitié plus d'énergie, mais un contrôle raté coûte deux degrés de confiance.",
	&"hospital": "une décharge de pylône inquiète deux fois moins, mais un milicien soigné en encaisse une de plus.",
	&"glasshouse": "le savoir-faire des verriers compte double, mais une famille sans travail part deux fois plus vite.",
	&"refuge": "deux assaillants de moins à chaque vague, mais les vagues se suivent de plus près.",
}


## Où en est un grand chantier : « étape 2 sur 3 · plaques 40 / 200 · silicium 12 / 120 ».
static func describe_work(work: WorksSystem.Work) -> String:
	if work.is_finished():
		return "en service"
	var parts: Array[String] = ["étape %d sur %d" % [work.stage + 1, work.stages.size()]]
	for item: StringName in work.get_needs():
		parts.append("%s %d / %d" % [NAMES[item], work.get_used(item), work.get_needs()[item]])
	return " · ".join(parts)
