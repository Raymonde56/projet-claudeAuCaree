class_name JournalsView
extends Node3D
## Les journaux qui attendent sur la carte. Lit l'histoire, sans la modifier.

var _story: StorySystem
var _factory: FactorySystem
var _stands: Dictionary[StringName, JournalStand] = {}


func setup(story: StorySystem, factory: FactorySystem, control_map: ControlMap) -> void:
	_story = story
	_factory = factory
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	control_map.apply_to(material)
	for id: StringName in story.hidden_journals:
		_stands[id] = JournalStand.new(story.hidden_journals[id], material)
		add_child(_stands[id])


func refresh(delta: float) -> void:
	for id: StringName in _stands.keys():
		if not _story.hidden_journals.has(id):
			_stands[id].queue_free()
			_stands.erase(id)
			continue
		_stands[id].is_reached = _story.reached_journals.has(id)
		# Une machine posée dessus le recouvre : son repère reste au-dessus d'elle.
		_stands[id].visible = _factory.get_building_at(_story.hidden_journals[id]) == null
		_stands[id].refresh(delta)
