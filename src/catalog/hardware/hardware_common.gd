class_name HardwareCommon
## Shared parameters and geometry helpers for stands, arms and clamps.
## Direction angles rotate about +Y; 0° points toward -Z (away from the drummer).
## A tilt of t° with direction 0° leans an axis toward +Z, so the near edge of
## whatever sits on it dips toward the drummer.


static func finish_param() -> ParamDef:
	return ParamDef.choice("hardware", "Hardware finish", Materials.HARDWARE_FINISHES, "chrome").in_group("Finish")


static func leg_params(min_cm: float, max_cm: float, default_cm: float) -> Array[ParamDef]:
	return [
		ParamDef.number("leg_spread", "Leg spread", "cm", min_cm, max_cm, default_cm).in_group("Legs"),
		ParamDef.choice("braced", "Legs", [["single", "Single-braced"], ["double", "Double-braced"]], "double").in_group("Legs"),
	]


## Horizontal unit vector for a direction angle (0° → -Z).
static func heading(direction_deg: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(direction_deg)) * Vector3(0, 0, -1)


## Unit axis tilted `tilt_deg` from +Y, leaning toward +Z when direction is 0°.
static func tilted_axis(tilt_deg: float, direction_deg: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(direction_deg)) * (Basis(Vector3.RIGHT, deg_to_rad(tilt_deg)) * Vector3.UP)


## Unit vector `angle_deg` down from straight up, heading `direction_deg` (0° → -Z).
static func arm_dir(angle_deg: float, direction_deg: float) -> Vector3:
	var a := deg_to_rad(angle_deg)
	return Basis(Vector3.UP, deg_to_rad(direction_deg)) * Vector3(0, cos(a), -sin(a))


## Where a cymbal rests on a tilter whose knuckle is at `knuckle`.
static func tilter_top(knuckle: Vector3, axis: Vector3) -> Vector3:
	return knuckle + axis.normalized() * StandKit.TILTER_POST


## Adds a tilter at `knuckle` with its post along `axis`.
static func add_tilter(root: Node3D, knuckle: Vector3, axis: Vector3, finish: String) -> void:
	var t := StandKit.tilter(finish)
	t.transform = Socket.frame(knuckle, axis)
	root.add_child(t)


## Adds `node` with its +Y along `axis`, at `origin`.
static func put_along(root: Node3D, node: Node3D, origin: Vector3, axis: Vector3) -> Node3D:
	node.transform = Socket.frame(origin, axis)
	root.add_child(node)
	return node


## Tripod legs plus the telescoping main tube up to height_m. Returns the collar height in m.
static func base_and_tubes(root: Node3D, p: Dictionary, base_cm: float, height_m: float, sections: int = 3, leg_rotation_deg: float = 0.0, flat: bool = false) -> float:
	var finish: String = p.get("hardware", "chrome")
	var tri := StandKit.tripod(float(p.get("leg_spread", 55.0)), base_cm, finish, p.get("braced", "double"), flat)
	tri.rotation = Vector3(0, deg_to_rad(leg_rotation_deg), 0)
	root.add_child(tri)
	var base_m := Units.to_m(base_cm, "cm")
	var low := base_m * 0.42
	var tubes := StandKit.telescoping(maxf(Units.to_m(height_m, "m") - low, 0.05) * 100.0, finish, sections)
	tubes.position = Vector3(0, low, 0)
	root.add_child(tubes)
	return base_m


## The clamp-able part of a vertical main tube, from the collar to just below `top_m`.
static func main_tube(base_m: float, top_m: float) -> Socket:
	var lo := base_m + 0.02
	var hi := maxf(top_m - 0.06, lo + 0.05)
	return Socket.tube("tube", "Main tube", PackedVector3Array([Vector3(0, lo, 0), Vector3(0, hi, 0)]), StandKit.TUBE_R[0])
