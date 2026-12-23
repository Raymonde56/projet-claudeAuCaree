class_name CameraFeel
extends Resource
## Réglages du ressenti de la caméra. Valeurs du jeu : visuels/camera/camera_feel.tres.

@export_group("Déplacement")
## Vitesse au sol en régime établi, multipliée par la distance : on va plus vite vu de haut.
@export var move_speed: float = 0.9
## Plus la valeur est grande, plus la pleine vitesse est atteinte vite.
@export var move_acceleration: float = 9.0
## Plus la valeur est petite, plus la caméra glisse longtemps après la commande.
@export var move_friction: float = 7.0

@export_group("Orbite")
## Radians par seconde au clavier.
@export var turn_speed: float = 1.8
@export var tilt_speed: float = 1.1
@export var orbit_acceleration: float = 10.0
@export var orbit_friction: float = 9.0
## Radians pour une souris qui traverse toute la hauteur de l'écran.
@export var drag_turn: float = 3.4
@export_range(5.0, 89.0) var min_pitch_degrees: float = 28.0
@export_range(5.0, 89.0) var max_pitch_degrees: float = 86.0
@export_range(5.0, 89.0) var start_pitch_degrees: float = 54.0

@export_group("Zoom")
@export var min_distance: float = 5.0
@export var max_distance: float = 45.0
@export var start_distance: float = 24.0
## Rapport de distance pour un cran de molette.
@export var zoom_step: float = 1.18
## Rapidité du ressort de zoom.
@export var zoom_stiffness: float = 11.0

@export_group("Zoom vers une machine")
@export var focus_distance: float = 8.0
@export var focus_stiffness: float = 6.0

@export_group("Limites")
## Rapidité du retour dans la zone quand l'inertie en fait sortir.
@export var edge_stiffness: float = 9.0
