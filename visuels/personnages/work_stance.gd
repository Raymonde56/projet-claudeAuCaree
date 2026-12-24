class_name WorkStance
extends RefCounted
## Où un personnage se tient pour travailler, et ce qu'il regarde. Chaque choix essaie plusieurs places et garde la plus
## dégagée : personne dans une machine, sur un tapis, sous un câble ni sur les pieds d'un autre.

## Un cran de préférence vaut cette surface de chevauchement, en cellules carrées.
const RANK_COST: float = 0.004
const CABLE_COST: float = 0.05
## Opérateur face à la machine, pupitre contre le socle.
const FRONT: float = 0.76
const FRONT_AREA: Rect2 = Rect2(-0.15, 0.455, 0.3, 0.44)
## Opérateur dans le couloir entre la machine et un tapis, de profil.
const AISLE: float = 0.522
const AISLE_AREA: Rect2 = Rect2(-0.24, 0.455, 0.58, 0.13)
const AISLE_SHIFT: float = -0.08
## Opérateur au coin de la machine, quand un tapis arrive au milieu de la paroi.
const CORNER_SHIFT: float = 0.58
## Côtés d'une machine : sa droite, l'arrière, sa gauche. Jamais celui de la sortie.
const SIDES: Array[int] = [0, 2, 1]
## Frapper par-dessus un pupitre ou contre un poteau de câble vaut ce détour, en cellules.
const DESK_COST: float = 8.0
const DESK_ROOM: float = 0.21
const POLE_ROOM: float = 0.13
## Places essayées le long d'un câble, et écart entre les deux points qui donnent sa pente.
const CUT_CHOICES: int = 80
const CUT_AHEAD: float = 0.005
## Par mètre entre la pince et le milieu du câble, puis au-delà de l'ouverture que laisse la rupture.
const OFF_CENTER_COST: float = 1.5
const CUT_ROOM: float = CablePath.CUT_GAP * 0.4
const FAR_FROM_CUT_COST: float = 10.0
## Par mètre hors de portée de la pince, ou par radian de pente en trop.
const UNREACHABLE_COST: float = 1000.0
const BODY_HALF: float = 0.15
## Distance au centre de la machine.
const REFUGE: float = 1.65
## Tête des vis du noyau : distance au centre, puis hauteur. Comme core() dans assets/modeles/source/batiments.py.
const CORE_SCREW: Vector2 = Vector2(0.429, 0.23)

## Coup sur un camion : milieu de la cabine vers l'avant, hauteur et demi-largeur de sa tôle, en mètres.
const TRUCK_HIT: Vector3 = Vector3(0.3, 0.3, 0.17)

var place: Vector2
var facing: Vector2
## Emprise au sol, pour que les autres l'évitent.
var area: Rect2
var clip: FigureClips.Clip
## Pour couper : hauteur du câble au-dessus des pieds, à l'échelle 1, et sa pente vers la droite du personnage.
var cable_height: float = FigureClips.CUT_HEIGHT
var cable_slope: float = 0.0
## Pour frapper : point touché dans le monde, sa hauteur au-dessus des pieds, à l'échelle 1, et inclinaison du manche à l'impact.
var hit_point: Vector3
var hit_height: float = FigureClips.HIT_HEIGHT
var hit_lean: float = FigureClips.HIT_LEAN
var cost: float = 0.0


static func at_post(footing: Footing, building: Building) -> WorkStance:
	var best: WorkStance = null
	var rank: int = 0
	for mode: int in 3:
		for side: int in SIDES:
			for way: int in ([1, -1] if mode > 0 else [1]):
				var frame: Transform2D = _get_side_frame(building, side)
				var stance: WorkStance = WorkStance.new()
				match mode:
					0:
						stance._set_place(frame, Vector2(0.0, FRONT), Vector2.UP, FRONT_AREA)
					1:
						stance._set_place(frame, Vector2(AISLE_SHIFT * way, AISLE), Vector2.RIGHT * way,
								AISLE_AREA if way == 1 else Rect2(-AISLE_AREA.end.x, AISLE_AREA.position.y, AISLE_AREA.size.x, AISLE_AREA.size.y))
					_:
						stance._set_place(frame, Vector2(CORNER_SHIFT * way, FRONT), Vector2.UP,
								Rect2(FRONT_AREA.position + Vector2(CORNER_SHIFT * way, 0.0), FRONT_AREA.size))
				stance.cost = footing.get_overlap(stance.area, building.id) + rank * RANK_COST
				if footing.is_under_cable(stance.place, BODY_HALF, OperatorsView.SIZE * FigureRig.HEIGHT):
					stance.cost += CABLE_COST
				rank += 1
				if best == null or stance.cost < best.cost:
					best = stance
	return best


## Où se réfugie l'opérateur dont on casse la machine : quelques pas en arrière, tourné vers elle.
static func at_refuge(footing: Footing, building: Building, post: WorkStance) -> WorkStance:
	var choices: Array[WorkStance] = []
	var angle: float = (-post.facing).angle() - PI / 2.0
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var frame: Transform2D = Transform2D(angle + turn, Vector2(building.cell))
		choices.append(_make_standing(frame, Vector2(0.0, REFUGE), Vector2.UP, FigureClips.Clip.WORRY))
	return _pick_nearest(footing, choices, post.place)


## Pour frapper une machine : là où la masse arrive à plat sur la vraie tôle, au plus près et loin de l'opérateur.
static func to_hit(footing: Footing, building: Building, from: Vector2, size: float) -> WorkStance:
	var choices: Array[WorkStance] = []
	for strike: HammerStrikes.Strike in HammerStrikes.get_strikes(building.type.id, size):
		var frame: Transform2D = Transform2D(building.rotation_steps * PI / 2.0 + strike.angle, Vector2(building.cell))
		var figure: Vector3 = HammerStrikes.get_figure(strike, size).origin
		var stance: WorkStance = _make_standing(frame, Vector2(figure.x, figure.z), Vector2.UP, FigureClips.Clip.HIT)
		var point: Vector2 = frame * Vector2(strike.point.x, strike.point.z)
		stance.hit_point = Vector3(point.x, strike.point.y, point.y)
		stance.hit_height = (strike.point.y - footing.get_ground(stance.place)) / size
		stance.hit_lean = strike.lean
		stance.cost = strike.cost
		if footing.has_desk_between(stance.place, point, DESK_ROOM):
			stance.cost += DESK_COST
		if footing.has_pole_between(stance.place, point, POLE_ROOM):
			stance.cost += DESK_COST
		choices.append(stance)
	return _pick_nearest(footing, choices, from)


## Pour frapper un camion arrêté : contre sa cabine, d'un côté ou de l'autre. `truck` : sa place dans le monde, l'avant vers x.
static func to_hit_truck(footing: Footing, truck: Transform3D, from: Vector2, size: float) -> WorkStance:
	var choices: Array[WorkStance] = []
	var forward: Vector2 = Vector2(truck.basis.x.x, truck.basis.x.z).normalized()
	for side: float in [1.0, -1.0]:
		var frame: Transform2D = Transform2D(forward * side, forward.orthogonal() * -side, Vector2(truck.origin.x, truck.origin.z))
		var strike: HammerStrikes.Strike = HammerStrikes.Strike.new()
		strike.point = Vector3(TRUCK_HIT.x * side, TRUCK_HIT.y, TRUCK_HIT.z)
		strike.lean = FigureClips.HIT_LEAN
		var figure: Vector3 = HammerStrikes.get_figure(strike, size).origin
		var stance: WorkStance = _make_standing(frame, Vector2(figure.x, figure.z), Vector2.UP, FigureClips.Clip.HIT)
		var point: Vector2 = frame * Vector2(strike.point.x, strike.point.z)
		stance.hit_point = Vector3(point.x, strike.point.y, point.y)
		stance.hit_height = (strike.point.y - footing.get_ground(stance.place)) / size
		stance.hit_lean = strike.lean
		choices.append(stance)
	return _pick_nearest(footing, choices, from)


## Pour couper un câble : à côté, les lames de part et d'autre du vrai tracé, là où il passe à une hauteur que la pince atteint.
static func to_cut(footing: Footing, link: NetworkLink, from: Vector2, size: float) -> WorkStance:
	var choices: Array[WorkStance] = []
	var path: CablePath = footing.routes.get_path(link)
	var along: Vector2 = Vector2(path.span.x, path.span.z).normalized()
	var middle: Vector3 = path.get_point(CablePath.MIDDLE)
	for i: int in range(1, CUT_CHOICES):
		var u: float = float(i) / CUT_CHOICES
		var cable: Vector3 = path.get_point(u)
		var ahead: Vector3 = path.get_point(u + CUT_AHEAD) - path.get_point(u - CUT_AHEAD)
		var slope: float = atan2(ahead.y, Vector2(ahead.x, ahead.z).length())
		var off_center: float = Vector2(cable.x, cable.z).distance_to(Vector2(middle.x, middle.z))
		for side: float in [1.0, -1.0]:
			var frame: Transform2D = Transform2D(along * side, along.orthogonal() * -side, Vector2(cable.x, cable.z))
			var stance: WorkStance = _make_standing(frame, Vector2(0.0, FigureClips.CUT_REACH * size), Vector2.UP, FigureClips.Clip.CUT)
			stance.cable_height = (cable.y - footing.get_ground(stance.place)) / size
			# Le personnage regarde le câble : sa droite est du côté `side` du tracé.
			stance.cable_slope = clampf(slope * side, FigureClips.CUT_SLOPES.x, FigureClips.CUT_SLOPES.y)
			# Le câble rompt au milieu : la pince reste dans l'ouverture si elle le peut.
			stance.cost = off_center * OFF_CENTER_COST + maxf(off_center - CUT_ROOM, 0.0) * FAR_FROM_CUT_COST
			stance.cost += UNREACHABLE_COST * absf(stance.cable_height - clampf(stance.cable_height, FigureClips.CUT_LOWEST, FigureClips.CUT_HIGHEST))
			stance.cost += UNREACHABLE_COST * absf(slope * side - stance.cable_slope)
			choices.append(stance)
	return _pick_nearest(footing, choices, from)


## Pour démonter le noyau : à genoux devant une trappe, la pointe du tournevis sur la vis.
static func to_repair(footing: Footing, core: Building, from: Vector2, size: float) -> WorkStance:
	var choices: Array[WorkStance] = []
	var tip: Vector3 = FigureClips.SCREW_TIP * size
	for side: int in 4:
		choices.append(_make_standing(_get_side_frame(core, side), Vector2(-tip.z, CORE_SCREW.x + tip.x), Vector2.UP, FigureClips.Clip.REPAIR))
	return _pick_nearest(footing, choices, from)


## Numéro du geste de travail, fait sur mesure pour la cible. `is_reaching` : les lames s'approchent encore du câble.
func fit_clip(is_reaching: bool = false) -> int:
	match clip:
		FigureClips.Clip.CUT:
			return PoseAtlas.fit_cut(cable_height, cable_slope, is_reaching)
		FigureClips.Clip.HIT:
			return PoseAtlas.fit_hit(hit_height, hit_lean)
	return clip


static func _pick_nearest(footing: Footing, choices: Array[WorkStance], from: Vector2) -> WorkStance:
	var best: WorkStance = null
	for stance: WorkStance in choices:
		# Une place encombrée ne sert qu'en dernier recours.
		stance.cost += stance.place.distance_to(from) + 100.0 * footing.get_overlap(stance.area)
		if best == null or stance.cost < best.cost:
			best = stance
	return best


static func _make_standing(frame: Transform2D, local: Vector2, look: Vector2, new_clip: FigureClips.Clip) -> WorkStance:
	var stance: WorkStance = WorkStance.new()
	stance._set_place(frame, local, look, Rect2(local - Vector2.ONE * BODY_HALF, Vector2.ONE * BODY_HALF * 2.0))
	stance.clip = new_clip
	return stance


# Repère d'un côté : x le long de la paroi, y vers l'extérieur. Côté 0 = la droite du bâtiment, puis on tourne.
static func _get_side_frame(building: Building, side: int) -> Transform2D:
	return Transform2D((building.rotation_steps + side) * PI / 2.0, Vector2(building.cell))


func _set_place(frame: Transform2D, local: Vector2, look: Vector2, footprint: Rect2) -> void:
	place = frame * local
	facing = frame.basis_xform(look)
	area = frame * footprint
