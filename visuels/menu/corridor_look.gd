class_name CorridorLook
extends Resource
## Aspect du couloir de l'écran titre à un chapitre. Les parts vont de 0 à 1.

@export_group("Emprise de l'IA")
## Part des machines tenues par l'IA, à gauche (côté humain) et à droite.
@export var held_left: float = 0.0
@export var held_right: float = 0.5
## Propreté d'une machine tenue, d'une machine qui échappe à l'IA, et du bâtiment.
@export var held_control: float = 1.0
@export var loose_control: float = 0.0
@export var hall_control: float = 0.0
## Part des machines remplacées par des modules d'émail.
@export var modern_left: float = 0.0
@export var modern_right: float = 0.0
## Part des travées aux poteaux habillés.
@export var casings: float = 0.0
@export var has_floor_lines: bool = false
@export var has_ribbons: bool = false
@export var shuttles: int = 0

@export_group("Chapitre")
## Bâtiments du jeu posés dans le couloir : ceux que le joueur connaît à ce chapitre.
@export var machines: Array[StringName] = [&"extractor", &"smelter"]
## Ce qu'on voit au bout du couloir.
@export var horizon: CorridorHorizon.Place = CorridorHorizon.Place.NONE
## Lumière du dehors, au bout du couloir.
@export var glow: float = 0.0
## Part des maisons éclairées par l'usine : fenêtres blanches au lieu d'ambre.
@export var served: float = 0.0
## Banderoles du syndicat sur les ponts.
@export var has_banners: bool = false

@export_group("Ruine")
@export var broken_panes: float = 0.0
@export var dirt: float = 0.0
## Part des travées avec des gravats, puis avec des câbles qui pendent.
@export var rubble: float = 0.0
@export var cables: float = 0.0
@export var wetness: float = 0.0
@export var polish: float = 0.0

@export_group("Lumière")
## Part des vieilles lampes qui marchent encore, et part du temps où elles hésitent.
@export var sodium_lamps: float = 0.0
@export var sodium_fault: float = 0.0
@export var signal_fault: float = 0.0
@export var daylight: float = 1.0
@export var sun: float = 0.3
@export var ambient: float = 0.4
@export var fog_color: Color = Color("3c4242")
@export var fog_end: float = 62.0
@export var haze: float = 0.03

@export_group("Caméra")
## Mètres par seconde.
@export var speed: float = 1.0
