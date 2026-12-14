class_name StarterKits
## Ready-made kits to start from. The throne sits at (0, 35 cm) facing -Z.


static func names() -> PackedStringArray:
	return PackedStringArray(["Rock 5-piece"])


static func build(kit_name: String) -> Dictionary:
	match kit_name:
		"Rock 5-piece":
			return _rock()
	push_error("Unknown starter kit '%s'" % kit_name)
	return KitDoc.new_doc()


## Classic rock kit: 22" kick with two rack toms on it, 16" floor tom, 14" snare,
## 14" hi-hats, 16" and 18" crashes and a 20" ride on boom stands.
static func _rock() -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	var kick := b.on_floor("kick_drum", 8, -51, 0, {"tom_mount": true})
	b.on(kick, "pedal", "kick_pedal")
	var snare_stand := b.on_floor("snare_stand", -10, 0, 0, {"height": 60.0})
	b.on(snare_stand, "basket", "snare_drum")
	var hh := b.on_floor("hihat_stand", -42, -18, 20)
	b.on(hh, "top", "hihat_cymbals")
	var holder := b.on(kick, "mount", "double_tom_holder", {"left_out": 70.0, "right_out": 70.0})
	b.on(holder, "post_left", "rack_tom", {"diameter": 10.0, "depth": 8.0}, 0.5, -25)
	b.on(holder, "post_right", "rack_tom", {"diameter": 12.0, "depth": 9.0}, 0.5, 25)
	b.on_floor("floor_tom", 50, 5)
	var crash_l := b.on_floor("boom_cymbal_stand", -70, -55, 0, {"height": 110.0, "boom_direction": -120.0, "tilt_direction": 147.0})
	b.on(crash_l, "top", "cymbal", {"kind": "crash", "size": 16.0})
	var crash_r := b.on_floor("boom_cymbal_stand", 45, -95, 0, {"height": 115.0, "boom_direction": 130.0, "tilt_direction": -138.0})
	b.on(crash_r, "top", "cymbal", {"kind": "crash", "size": 18.0})
	var ride := b.on_floor("boom_cymbal_stand", 85, -45, 0, {"height": 100.0, "boom_angle": 75.0, "boom_direction": 90.0, "tilt": 10.0, "tilt_direction": -117.0})
	b.on(ride, "top", "cymbal", {"kind": "ride", "size": 20.0, "weight": "heavy"})
	return b.doc("Rock 5-piece")
