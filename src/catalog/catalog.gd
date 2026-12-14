class_name Catalog
## Registers every part type with PartRegistry. Safe to call more than once.


static func _types() -> Array[PartType]:
	return [
		KickDrum.new(), SnareDrum.new(), RackTom.new(), FloorTom.new(),
		Cymbal.new(), HihatCymbals.new(), CymbalStack.new(),
	]


static func register_all() -> void:
	for t in _types():
		if PartRegistry.get_type(t.id) == null:
			PartRegistry.register(t)
