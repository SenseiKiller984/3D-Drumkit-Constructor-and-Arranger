class_name Catalog
## Registers every part type with PartRegistry. Safe to call more than once.


static func _types() -> Array[PartType]:
	return [
		KickDrum.new(), SnareDrum.new(), RackTom.new(), FloorTom.new(),
		Cymbal.new(), HihatCymbals.new(), CymbalStack.new(),
		Throne.new(), KickPedal.new(), HihatStand.new(),
		CymbalStand.new("straight_cymbal_stand"), CymbalStand.new("boom_cymbal_stand"),
		SnareStand.new(), TomStand.new("tom_stand"), TomStand.new("double_tom_stand"),
		TomArm.new(), DoubleTomHolder.new(), CymbalArm.new(), MultiClamp.new(),
		DrumRack.new(), CymbalStand.new("mini_boom_stand"), CymbalStand.new("low_profile_stand"),
		CymbalStand.new("flat_base_stand"), HoopClamp.new(), PercussionArm.new(), CymbalStacker.new(),
		ClosedHihatArm.new(), RemoteHihat.new("remote_hihat_pedal"), RemoteHihat.new("remote_hihat_top"),
		GongStand.new(), Gong.new(), PercussionStand.new(),
	]


static func register_all() -> void:
	for t in _types():
		if PartRegistry.get_type(t.id) == null:
			PartRegistry.register(t)
