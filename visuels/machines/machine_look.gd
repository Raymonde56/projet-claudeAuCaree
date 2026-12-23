class_name MachineLook
extends RefCounted
## Ce que montre un bâtiment selon son état. Chaque état se lit au mouvement et à la lumière :
##
##   en marche   pièce mobile à pleine vitesse, liseré blanc fixe, braise vive
##   en attente  pièce arrêtée, liseré faible, braise couvante
##   ralentie    pièce lente, liseré qui bat, braise basse
##   à l'arrêt   tout est éteint, rouillé, avec une vieille lampe au sodium
##   épave       noircie, cabossée, penchée, sans aucune lampe

const FULL_LAMP: float = 1.0
const IDLE_LAMP: float = 0.1
const SLOWED_LAMP: float = 0.05
const BLINKS_PER_SECOND: float = 0.9
const BLINK_SHARE: float = 0.4
const IDLE_HEAT: float = 0.22
const SLOWED_HEAT: float = 0.5
const FLICKER: float = 0.12

## Lampe de l'IA, de 0 à 1.
var power: float = 0.0
var old_lamp: float = 0.0
var heat: float = 0.0
var wreck: float = 0.0
## Vitesse visée par la pièce mobile, 1 = pleine vitesse d'un ouvrier.
var speed: float = 0.0


## `online` : l'IA y est présente (câbles intacts et noyau en marche). `time` : secondes réelles, pour les battements.
static func read(building: Building, online: bool, operator_speed: float, time: float) -> MachineLook:
	var look: MachineLook = MachineLook.new()
	if building.is_broken():
		look.wreck = 1.0
		return look
	look.old_lamp = 1.0
	if not building.is_machine():
		look.power = FULL_LAMP if online else 0.0
		look.speed = 1.0 if online else 0.0
		return look
	match building.state:
		Building.RUNNING:
			look.power = FULL_LAMP
			look.speed = operator_speed
			look.heat = 1.0 + FLICKER * sin(time * 9.0 + building.id) * sin(time * 5.3)
		Building.SLOWED:
			look.power = FULL_LAMP if fposmod(time * BLINKS_PER_SECOND, 1.0) < BLINK_SHARE else SLOWED_LAMP
			look.speed = operator_speed * building.network_speed
			look.heat = SLOWED_HEAT
		Building.IDLE:
			look.power = IDLE_LAMP
			look.heat = IDLE_HEAT
	# Câble coupé ou noyau arrêté : la machine peut tourner au ralenti, mais l'IA n'y est plus.
	if not online:
		look.power = 0.0
	return look
