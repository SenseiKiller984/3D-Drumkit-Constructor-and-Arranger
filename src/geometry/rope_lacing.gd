class_name RopeLacing
## Rope or cord laced in a closed V zig-zag between two rings round a drum's
## axis (local Y): taiko heads tied together, a talking drum's cords.

const CACHE_MAX := 64

## Built zig-zags by size and level. Sizes are sliders, so the cache is bounded.
static var _cache := {}


## Point 2i on ring A (radius r_a at height y_a) at angle TAU × i / pairs;
## point 2i + 1 on ring B halfway round to the next; the last repeats the
## first. Angle a is at (r sin a, y, r cos a).
static func zigzag_points(r_a: float, y_a: float, r_b: float, y_b: float, pairs: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in pairs:
		var a := TAU * float(i) / float(pairs)
		pts.append(Vector3(r_a * sin(a), y_a, r_a * cos(a)))
		var b := TAU * (float(i) + 0.5) / float(pairs)
		pts.append(Vector3(r_b * sin(b), y_b, r_b * cos(b)))
	pts.append(pts[0])
	return pts


## The zig-zag as a rope of radius `rope_r`. Meta "lathe_radius", so the
## overlap guard sees a cylinder round the drum.
static func zigzag(r_a: float, y_a: float, r_b: float, y_b: float, pairs: int, rope_r: float) -> Mesh:
	var key := "%.5f:%.5f:%.5f:%.5f:%d:%.5f:%s" % [r_a, y_a, r_b, y_b, pairs, rope_r, Detail.level]
	if _cache.has(key):
		return _cache[key]
	var m := MeshKit.tube_path(zigzag_points(r_a, y_a, r_b, y_b, pairs), rope_r, 6 if Detail.high() else 4)
	m.set_meta("lathe_radius", maxf(r_a, r_b) + rope_r)
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[key] = m
	return m
