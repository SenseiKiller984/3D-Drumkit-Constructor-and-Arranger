class_name StarterKits
## Ready-made kits to start from. The throne sits at (0, 35 cm) facing -Z.


static func names() -> PackedStringArray:
	return PackedStringArray(["Jazz 4-piece", "Rock 5-piece", "Fusion", "Metal double-kick", "Hybrid"])


static func build(kit_name: String) -> Dictionary:
	match kit_name:
		"Jazz 4-piece":
			return _jazz()
		"Rock 5-piece":
			return _rock()
		"Fusion":
			return _fusion()
		"Metal double-kick":
			return _metal()
		"Hybrid":
			return _hybrid()
	push_error("Unknown starter kit '%s'" % kit_name)
	return KitDoc.new_doc()


## Classic rock kit: 22" kick with two rack toms on it, 16" floor tom, 14" snare,
## 14" hi-hats, 16" and 18" crashes and a 20" ride on boom stands.
static func _rock() -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	var kick := b.on_floor("kick_drum", 8, -51, 0, {"tom_mount": true})
	b.on(kick, "pedal", "kick_pedal")
	var snare_stand := b.on_floor("snare_stand", -12, 0, 50, {"height": 60.0})
	b.on(snare_stand, "basket", "snare_drum")
	var hh := b.on_floor("hihat_stand", -48, -18, 20)
	b.on(hh, "top", "hihat_cymbals")
	var holder := b.on(kick, "mount", "double_tom_holder", {"left_out": 70.0, "right_out": 70.0})
	b.on(holder, "post_left", "rack_tom", {"diameter": 10.0, "depth": 8.0}, 0.5, -25)
	b.on(holder, "post_right", "rack_tom", {"diameter": 12.0, "depth": 9.0}, 0.5, 25)
	b.on_floor("floor_tom", 50, 5)
	var crash_l := b.on_floor("boom_cymbal_stand", -70, -55, 0, {"height": 110.0, "boom_direction": -120.0, "tilt_direction": 147.0})
	_cymbal(b, crash_l, "crash", {"size": 16.0})
	var crash_r := b.on_floor("boom_cymbal_stand", 45, -95, 0, {"height": 115.0, "boom_direction": 130.0, "tilt_direction": -138.0})
	_cymbal(b, crash_r, "crash", {"size": 18.0})
	var ride := b.on_floor("boom_cymbal_stand", 85, -45, 0, {"height": 100.0, "boom_angle": 75.0, "boom_direction": 90.0, "tilt": 10.0, "tilt_direction": -117.0})
	_cymbal(b, ride, "ride", {"size": 20.0, "weight": "heavy"})
	return b.doc("Rock 5-piece")


## Puts `type_id` on tube `socket` of `parent` at `along` the way the app
## does (clamp, then an arm if needed), facing `facing` (zero = the drummer).
## `params` go to the piece, `arm` to its arm, `clamp` to the clamp. Returns
## the ids, clamp first and the piece last.
## A single cymbal of the old entry's `kind` on `parent`'s top post.
static func _cymbal(b: KitBuilder, parent: String, kind: String, params: Dictionary) -> String:
	var c := Cymbal.from_kind(kind, params)
	return b.on(parent, "top", c[0], c[1])


static func _clamped(b: KitBuilder, parent: String, socket: String, along: float, type_id: String, params: Dictionary = {}, arm: Dictionary = {}, clamp: Dictionary = {}, facing: Vector3 = Vector3.ZERO) -> PackedStringArray:
	var specs := PlanAdd.clamp_chain(b.doc(""), type_id, parent, socket, along, facing)
	var ids := {}
	var out := PackedStringArray()
	if specs.is_empty():
		push_error("StarterKits: %s does not fit on %s" % [type_id, socket])
		return out
	for sp in specs:
		var pl: Dictionary = sp["placement"]
		var on_id: String = ids[pl["parent_ref"]] if pl.has("parent_ref") else pl["parent"]
		var extra: Dictionary = params if sp["type"] == type_id else (clamp if sp["type"] == "multi_clamp" else arm)
		var id := b.on(on_id, pl["socket"], sp["type"], (sp["params"] as Dictionary).merged(extra, true), pl.get("along", 0.5), pl.get("spin", 0.0))
		ids[sp["ref"]] = id
		out.append(id)
	return out


## Tilt direction (degrees) for a straight stand at (x, z) cm whose cymbal
## should face the drummer on the throne at (0, 35 cm).
static func _facing(x_cm: float, z_cm: float) -> float:
	return rad_to_deg(atan2(-x_cm, 35.0 - z_cm))


## Bop jazz: small 18" bass drum with one tom on it, 14" floor tom, and a
## 20" ride and 18" crash-ride on light straight stands.
static func _jazz() -> Dictionary:
	var b := KitBuilder.new()
	var wood := {"finish": "wood_natural"}
	b.on_floor("throne", 0, 35, 0, {"seat_height": 54.0})
	var kick := b.on_floor("kick_drum", 4, -44, 0, wood.merged({"diameter": 18.0, "depth": 14.0, "tom_mount": true, "port": false}))
	b.on(kick, "pedal", "kick_pedal")
	var snare_stand := b.on_floor("snare_stand", -12, 0, 50, {"height": 56.0})
	b.on(snare_stand, "basket", "snare_drum", wood.merged({"depth": 5.0}))
	var hh := b.on_floor("hihat_stand", -48, -18, 20)
	b.on(hh, "top", "hihat_cymbals", {"size": 14.0, "finish": "dark"})
	var arm := b.on(kick, "mount", "tom_arm", {"height": 9.0, "reach": 16.0})
	b.on(arm, "post", "rack_tom", wood.merged({"diameter": 12.0, "depth": 8.0}))
	b.on_floor("floor_tom", 46, 2, 0, wood.merged({"diameter": 14.0, "depth": 14.0, "batter_height": 54.0}))
	var ride := b.on_floor("straight_cymbal_stand", 70, -38, 0, {"height": 96.0, "tilt": 12.0, "tilt_direction": _facing(70, -38)})
	_cymbal(b, ride, "ride", {"size": 20.0, "weight": "thin", "finish": "dark"})
	var crash := b.on_floor("straight_cymbal_stand", -52, -60, 0, {"height": 106.0, "tilt": 15.0, "tilt_direction": _facing(-52, -60)})
	_cymbal(b, crash, "crash_ride", {"size": 18.0, "weight": "thin", "finish": "dark"})
	return b.doc("Jazz 4-piece")


## Fusion: 20" bass drum, 8", 10" and 12" toms, a 10" side snare, 13" hi-hats
## plus a closed hi-hat on the ride stand, a splash, a stack and two crashes.
static func _fusion() -> Dictionary:
	var b := KitBuilder.new()
	var white := {"finish": "pearl_white"}
	b.on_floor("throne", 0, 35)
	var kick := b.on_floor("kick_drum", 6, -48, 0, white.merged({"diameter": 20.0, "depth": 16.0, "tom_mount": true}))
	b.on(kick, "pedal", "kick_pedal")
	var snare_stand := b.on_floor("snare_stand", -10, 0, 75, {"height": 60.0})
	b.on(snare_stand, "basket", "snare_drum", white.merged({"diameter": 14.0, "depth": 5.5}))
	var side_stand := b.on_floor("snare_stand", -70, -2, 0, {"height": 66.0, "tilt": 6.0})
	b.on(side_stand, "basket", "snare_drum", white.merged({"diameter": 10.0, "depth": 5.5, "shell": "steel"}))
	var hh := b.on_floor("hihat_stand", -42, -18, 20)
	b.on(hh, "top", "hihat_cymbals", {"size": 13.0})
	var holder := b.on(kick, "mount", "double_tom_holder", {"left_out": 55.0, "right_out": 55.0, "left_reach": 15.0, "right_reach": 15.0})
	b.on(holder, "post_left", "rack_tom", white.merged({"diameter": 8.0, "depth": 7.0}), 0.5, -20)
	b.on(holder, "post_right", "rack_tom", white.merged({"diameter": 10.0, "depth": 8.0}), 0.5, 20)
	var tom_stand := b.on_floor("tom_stand", 76, -60, 0, {"height": 66.0, "direction": 90.0})
	b.on(tom_stand, "post", "rack_tom", white.merged({"diameter": 12.0, "depth": 9.0}))
	b.on_floor("floor_tom", 56, 12, 0, white.merged({"diameter": 14.0, "depth": 14.0, "batter_height": 54.0}))
	var splash := Cymbal.from_kind("splash", {"size": 10.0})
	_clamped(b, hh, "tube", 0.8, splash[0], splash[1], {"length": 40.0, "angle": 50.0}, {}, Vector3(1, 0, -0.5))
	var stack_stand := b.on_floor("boom_cymbal_stand", -100, -12, 0, {"height": 122.0, "boom_direction": -90.0})
	b.on(stack_stand, "top", "cymbal_stack", {"top_kind": "china", "top_size": 12.0, "bottom_kind": "crash", "bottom_size": 16.0})
	var crash_l := b.on_floor("boom_cymbal_stand", -55, -82, 0, {"height": 120.0, "boom_direction": -150.0, "tilt_direction": 147.0})
	_cymbal(b, crash_l, "crash", {"size": 16.0, "weight": "thin"})
	var crash_r := b.on_floor("boom_cymbal_stand", 40, -82, 0, {"height": 118.0, "boom_direction": 130.0, "tilt_direction": -150.0})
	_cymbal(b, crash_r, "crash", {"size": 18.0, "weight": "thin"})
	var ride := b.on_floor("boom_cymbal_stand", 108, -32, 0, {"height": 100.0, "boom_angle": 70.0, "boom_direction": 125.0, "tilt": 10.0, "tilt_direction": _facing(76, -6)})
	_cymbal(b, ride, "ride", {"size": 20.0})
	_clamped(b, ride, "tube", 0.75, "hihat_cymbals", {"size": 13.0, "gap": 0.0}, {"length": 30.0}, {}, Vector3(-0.3, 0, 1))
	return b.doc("Fusion")


## Metal: wrap-around rack carrying the toms, tube toms, remote hi-hat and
## every cymbal; 22" bass drum with a double pedal, two floor toms, and a gong
## on its own stand behind the floor toms. The eight tube toms are two banks
## of four, one on each wing, turned toward the drummer. The front legs stand
## clear of the bass drum's spurs; the cymbal posts rise where no drum or
## tube is, and every arm and cymbal clears its neighbours, as built and
## mirrored.
static func _metal() -> Dictionary:
	var b := KitBuilder.new()
	var black := {"finish": "pearl_black", "hardware": "black"}
	var hw := {"hardware": "black"}
	b.on_floor("throne", 0, 35, 0, hw)
	var rack := b.on_floor("drum_rack", 0, -65, 0, hw.merged({"height": 70.0, "front_length": 125.0, "wing_angle": 65.0, "wing_length": 95.0}))
	var kick := b.on_floor("kick_drum", 0, -48, 0, black.merged({"diameter": 22.0, "depth": 18.0}))
	b.on(kick, "pedal", "kick_pedal", hw.merged({"style": "double", "drive": "direct"}))
	var snare_stand := b.on_floor("snare_stand", -12, 0, 80, hw.merged({"height": 60.0}))
	b.on(snare_stand, "basket", "snare_drum", black.merged({"depth": 6.5, "shell": "steel"}))
	var hh_pedal := b.on_floor("remote_hihat_pedal", -58, 2, 10, hw.merged({"cable_length": 250.0}))
	var hh_top := _clamped(b, rack, "wing_left", 0.85, "remote_hihat_top", hw.merged({"pedal": hh_pedal}), {}, hw)
	b.on(hh_top[-1], "top", "hihat_cymbals", {"size": 14.0, "finish": "brilliant"})
	for t in [[10.0, 8.0, "front_left", 0.33], [12.0, 9.0, "front_right", 0.16], [13.0, 10.0, "front_right", 0.76]]:
		_clamped(b, rack, t[2], t[3], "rack_tom", black.merged({"diameter": t[0], "depth": t[1]}), hw.merged({"reach": 16.0}), hw)
	b.on_floor("floor_tom", 42, 29, 0, black.merged({"diameter": 16.0, "depth": 16.0}))
	b.on_floor("floor_tom", 65, -22, -20, black.merged({"diameter": 18.0, "depth": 16.0}))
	var tubes := black.merged({"count": 4.0, "diameter": 5.0, "shortest": 9.0, "longest": 14.0})
	for bank in [["wing_left", 0.4, Vector3(0.5, 0, 0.865)], ["wing_right", 0.5, Vector3(-0.43, 0, 0.9)]]:
		_clamped(b, rack, bank[0], bank[1], "tube_toms", tubes, hw.merged({"height": 20.0, "reach": 10.0, "tilt": 0.0}), hw, bank[2])
	# [socket, along, kind, size, arm length, arm angle, the way the arm faces]
	for c in [
		["wing_left", 0.165, "crash", 18.0, 55.0, 0.0, Vector3(0.98, 0, 0.19)],
		["front_left", 0.75, "china", 18.0, 60.0, 40.0, Vector3(0.575, 0, 0.82)],
		["wing_right", 0.07, "china", 20.0, 60.0, 0.0, Vector3(-0.08, 0, 1.0)],
		["wing_right", 0.27, "crash", 19.0, 60.0, 35.0, Vector3(-0.99, 0, 0.11)],
		["wing_right", 0.685, "ride", 22.0, 60.0, 30.0, Vector3(-0.97, 0, 0.25)],
	]:
		var cym := Cymbal.from_kind(c[2], {"size": c[3], "finish": "brilliant"})
		_clamped(b, rack, c[0], c[1], cym[0], cym[1], hw.merged({"length": c[4], "angle": c[5]}), hw, c[6])
	var gong_stand := b.on_floor("gong_stand", 115, 55, -60, hw.merged({"frame_width": 100.0, "frame_height": 150.0}))
	b.on(gong_stand, "hang", "gong", {"size": 28.0})
	return b.doc("Metal double-kick")


## Hybrid: an acoustic four-piece with a mesh pad beside the rack tom, a
## sample multi-pad, a cymbal pad, a kick trigger with its own pedal and the
## sound module by the hi-hat.
static func _hybrid() -> Dictionary:
	var b := KitBuilder.new()
	var fade := {"finish": "satin_fade"}
	b.on_floor("throne", 0, 35)
	var kick := b.on_floor("kick_drum", 8, -51, 0, fade.merged({"tom_mount": true}))
	b.on(kick, "pedal", "kick_pedal")
	var snare_stand := b.on_floor("snare_stand", -10, 0, 75, {"height": 60.0})
	b.on(snare_stand, "basket", "snare_drum", fade)
	var hh := b.on_floor("hihat_stand", -42, -18, 20)
	b.on(hh, "top", "hihat_cymbals")
	var holder := b.on(kick, "mount", "double_tom_holder", {"left_out": 70.0, "right_out": 60.0, "right_reach": 10.0})
	b.on(holder, "post_left", "rack_tom", fade.merged({"diameter": 12.0, "depth": 9.0}), 0.5, -25)
	b.on(holder, "post_right", "mesh_pad", {"diameter": 10.0}, 0.5, 25)
	b.on_floor("floor_tom", 50, 5, 0, fade.merged({"diameter": 16.0, "depth": 16.0}))
	var pad_stand := b.on_floor("snare_stand", 80, -5, 0, {"height": 68.0, "tilt": 12.0, "tilt_direction": _facing(80, -5)})
	b.on(pad_stand, "basket", "multi_pad")
	var trigger := b.on_floor("kick_trigger_pad", -72, -22, 15)
	b.on(trigger, "pedal", "kick_pedal")
	_clamped(b, hh, "tube", 0.4, "drum_module", {}, {"height": 10.0, "reach": 20.0}, {}, Vector3(1, 0, 0.6))
	# Turned so no leg lands on the trigger pad; the boom points as before.
	var crash := b.on_floor("boom_cymbal_stand", -70, -55, 40, {"height": 110.0, "boom_direction": -160.0, "tilt_direction": 147.0})
	_cymbal(b, crash, "crash", {"size": 16.0})
	var pad := b.on_floor("boom_cymbal_stand", 45, -95, 0, {"height": 115.0, "boom_direction": 130.0, "tilt_direction": -138.0})
	b.on(pad, "top", "cymbal_pad", {"size": 16.0})
	var ride := b.on_floor("boom_cymbal_stand", 85, -45, 0, {"height": 100.0, "boom_angle": 75.0, "boom_direction": 90.0, "tilt": 10.0, "tilt_direction": -117.0})
	_cymbal(b, ride, "ride", {"size": 20.0})
	return b.doc("Hybrid")
