class_name CorridorLooks
extends Resource
## Les aspects du couloir, dans l'ordre des chapitres (corridor_looks.tres).

@export var looks: Array[CorridorLook] = []


## Un chapitre ajouté plus tard garde le dernier aspect connu.
func for_chapter(chapter: int) -> CorridorLook:
	return looks[clampi(chapter, 1, looks.size()) - 1]
