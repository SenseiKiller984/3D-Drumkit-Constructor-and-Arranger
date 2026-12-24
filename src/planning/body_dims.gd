class_name BodyDims
## Body sizes of a seated drummer from their height, in the throne's frame:
## origin at the throne's floor point, facing -Z, metres. Proportions follow
## standard anthropometric ratios of stature.


static func compute(height_cm: float, seat_height_m: float) -> Dictionary:
	var h := height_cm / 100.0
	var seat := seat_height_m
	var hip_y := seat + 0.045 * h
	var shoulder_y := seat + 0.338 * h
	var eye := Vector3(0.0, seat + 0.45 * h, -0.06 * h)
	return {
		"seat_y": seat,
		"hip_l": Vector3(-0.0955 * h, hip_y, 0.0),
		"hip_r": Vector3(0.0955 * h, hip_y, 0.0),
		"shoulder_l": Vector3(-0.1295 * h, shoulder_y, -0.04 * h),
		"shoulder_r": Vector3(0.1295 * h, shoulder_y, -0.04 * h),
		"eye": eye,
		# At eye height, beside and a little behind the eyes.
		"ear_l": Vector3(-0.0435 * h, eye.y, eye.z + 0.046 * h),
		"ear_r": Vector3(0.0435 * h, eye.y, eye.z + 0.046 * h),
		# Below the eyes and a little in front of them: where a vocal mic aims.
		"mouth": Vector3(0.0, seat + 0.405 * h, -0.07 * h),
		"upper_arm": 0.186 * h,
		"forearm": 0.146 * h,
		"thigh": 0.245 * h,
		"shank": 0.246 * h,
		# Arm plus a 30 cm stick, at 85 % for comfort.
		"hand_reach": 0.85 * 0.386 * h + 0.30,
		"foot_reach": 0.95 * 0.53 * h,
		"min_hand_y": seat - 0.20,
	}


## The body for a kit: the first throne's seat and the drummer height setting,
## moved into world space with the throne's transform. Empty with no throne.
static func for_kit(doc: Dictionary, world: Dictionary) -> Dictionary:
	var throne := KitDoc.first_throne(doc)
	if throne.is_empty() or not world["xforms"].has(throne["id"]):
		return {}
	var xf: Transform3D = world["xforms"][throne["id"]]
	var height_cm: float = float(doc.get("drummer", {}).get("height_cm", 175.0))
	var seat_m := Units.to_m(float(throne["params"].get("seat_height", 56.0)), "cm")
	var local := compute(height_cm, seat_m)
	var out := local.duplicate()
	for key in local:
		if local[key] is Vector3:
			out[key] = xf * (local[key] as Vector3)
	out["seat_y"] = xf.origin.y + seat_m
	out["min_hand_y"] = out["seat_y"] - 0.20
	out["height_cm"] = height_cm
	out["xform"] = xf
	return out
