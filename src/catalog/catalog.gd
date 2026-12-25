class_name Catalog
## Registers every part type with PartRegistry. Safe to call more than once.


static func _types() -> Array[PartType]:
	return [
		KickDrum.new(), SnareDrum.new(), SideSnare.new(), RackTom.new(), FloorTom.new(), CocktailDrum.new(), SubKick.new(),
		MarchingSnare.new(), MarchingTenors.new(), MarchingBass.new(),
		NagadoDaiko.new(), ShimeDaiko.new(), OkedoDaiko.new(), Surdo.new(), Repinique.new(), Caixa.new(), Bodhran.new(), TalkingDrum.new(), Cuica.new(), Tabor.new(),
		Cymbal.new("crash_cymbal"), Cymbal.new("splash_cymbal"), Cymbal.new("crash_ride_cymbal"),
		Cymbal.new("ride_cymbal"), Cymbal.new("china_cymbal"), Cymbal.new("pang_cymbal"),
		Cymbal.new("swish_cymbal"), Cymbal.new("effect_cymbal"), Cymbal.new("bell_cymbal"),
		ChimeStack.new("cup_chimes"), ChimeStack.new("crotales"),
		HihatCymbals.new(), CymbalStack.new(), SpiralStacker.new(), ClashCymbals.new(),
		Throne.new(), KickPedal.new(), HihatStand.new(),
		CymbalStand.new("straight_cymbal_stand"), CymbalStand.new("boom_cymbal_stand"),
		SnareStand.new(), TomStand.new("tom_stand"), TomStand.new("double_tom_stand"),
		TomArm.new(), DoubleTomHolder.new(), CymbalArm.new(), MultiClamp.new(),
		DrumRack.new(), CymbalStand.new("mini_boom_stand"), CymbalStand.new("low_profile_stand"),
		CymbalStand.new("flat_base_stand"), HoopClamp.new(), PercussionArm.new(), SideSnareHolder.new(), CymbalStacker.new(),
		ClosedHihatArm.new(), RemoteHihat.new("remote_hihat_pedal"), RemoteHihat.new("remote_hihat_top"),
		GongStand.new(), Gong.new(), PercussionStand.new(),
		GongDrum.new(), TubeToms.new(), RotoTom.new(), Timbales.new(),
		HandDrum.new("bongos"), HandDrum.new("conga"), HandDrum.new("djembe"),
		HandDrum.new("cajon"), HandDrum.new("frame_drum"), HandDrum.new("darbuka"),
		OrchestralDrum.new("timpani"), OrchestralDrum.new("concert_bass_drum"),
		PercussionAccessory.new("cowbell"), PercussionAccessory.new("jam_block"),
		PercussionAccessory.new("tambourine"), PercussionAccessory.new("bar_chimes"),
		PercussionAccessory.new("triangle"),
		ElectronicPad.new("mesh_pad"), ElectronicPad.new("cymbal_pad"), ElectronicPad.new("ride_pad"), ElectronicPad.new("hihat_pad"),
		ElectronicPad.new("kick_trigger_pad"),
		ElectronicPad.new("multi_pad"), ElectronicPad.new("drum_module"),
		Microphone.new("kick_mic"), Microphone.new("instrument_mic"), Microphone.new("clip_on_drum_mic"),
		Microphone.new("vocal_mic"), Microphone.new("pencil_condenser"), Microphone.new("large_diaphragm_condenser"),
		MicStand.new("round_base_mic_stand"), MicStand.new("boom_mic_stand"), MicStand.new("short_boom_mic_stand"),
		MicStand.new("overhead_boom_stand"), RimClip.new(),
		MixingConsole.new(), StageBox.new(), DiBox.new(),
		DrumRug.new(),
		StageDeck.new(), PaWing.new(), LoadingDock.new(), StageStairs.new(), LoadingRamp.new(),
		BoxTruss.new(), TrussCorner.new(), TrussTower.new(), ChainHoist.new(),
		RoofCanopy.new(), ScrimWall.new(),
		AcousticPanel.new("wall_panel"), AcousticPanel.new("ceiling_panel"), BassTrap.new(),
	]


static func register_all() -> void:
	for t in _types():
		if PartRegistry.get_type(t.id) == null:
			PartRegistry.register(t)
