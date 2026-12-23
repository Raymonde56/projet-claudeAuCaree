class_name EffectsFeel
extends Resource
## Réglages du ressenti des effets. Valeurs du jeu : visuels/effets/effects_feel.tres.
## Les durées sont en secondes de jeu : les effets suivent la pause et la vitesse.

@export_group("Machine détruite")
## Temps entre deux coups de masse d'un saboteur.
@export var hit_interval: float = 0.8
@export var hit_sparks: int = 14
@export var break_sparks: int = 70
@export var break_debris: int = 16
@export var break_dust: int = 26
## Retards des étincelles secondaires après la casse.
@export var break_echoes: Array[float] = [0.18, 0.5, 1.1]
@export var echo_sparks: int = 18
## Attente entre deux crachats d'une épave.
@export var wreck_interval: Vector2 = Vector2(1.6, 5.0)
@export var wreck_sparks: int = 7
@export var repair_dust: int = 22

@export_group("Éclair")
@export var flash_seconds: float = 0.28
@export var flash_energy: float = 5.0
@export var flash_range: float = 4.5

@export_group("Câble coupé")
## Écart et hauteur des deux bouts, qui pendent. À garder égaux à ceux de la vue réseau.
@export var cable_gap: float = 0.9
@export var cable_end_height: float = 0.37
## Un grésillement dure peu, puis le câble se tait un moment.
@export var crackle_seconds: Vector2 = Vector2(0.12, 0.45)
@export var silence_seconds: Vector2 = Vector2(0.25, 1.3)
@export var crackle_sparks: int = 10
@export var cut_sparks: int = 30

@export_group("Coupure de quartier")
## Côté d'une parcelle éclairée par une même lampe, en cellules.
@export var patch_cells: float = 2.0
## Temps entre la première et la dernière lampe éteinte.
@export var fall_seconds: float = 2.4
@export var return_seconds: float = 1.3
## Durée du vacillement d'une lampe avant qu'elle ne lâche.
@export var stutter_seconds: float = 0.5
## Part du hasard dans l'ordre des lampes : 0 = une vague régulière, 1 = au hasard.
@export_range(0.0, 1.0) var disorder: float = 0.45
## Baisse la plus forte des lampes pendant l'alerte.
@export_range(0.0, 1.0) var warning_dip: float = 0.45
@export_range(0.0, 1.0) var shade_strength: float = 0.72
