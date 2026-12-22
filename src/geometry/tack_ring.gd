class_name TackRing
## Rows of round-headed tacks nailed round a drum's head, as one mesh: tacks
## round local Y on a cylinder, each pointing straight out. Row k sits
## k × ROW_GAP below the first; odd rows are staggered half a step.

const SPACING := 0.025  # one tack per 2.5 cm round the ring
const ROW_GAP := 0.016
const CACHE_MAX := 64

## Built rings by size and level. Sizes are sliders, so the cache is bounded.
static var _cache := {}


## Tacks in one row round a ring of `radius` metres.
static func count_for(radius: float) -> int:
	return maxi(12, roundi(TAU * radius / SPACING))


## `rows` rows of tacks with heads of `head_r` metres, on a ring of `radius`;
## each row after the first sits `flare` metres further out (on a barrel that
## swells away from its head). Metas: "tacks" (how many) and "lathe_radius"
## (to the tack tops), so the overlap guard sees a cylinder.
static func mesh(radius: float, rows: int, head_r: float, flare := 0.0) -> Mesh:
	var key := "%.5f:%d:%.5f:%.5f:%s" % [radius, rows, head_r, flare, Detail.level]
	if _cache.has(key):
		return _cache[key]
	var n := count_for(radius)
	var step := TAU / float(n)
	var xforms: Array[Transform3D] = []
	for k in rows:
		var offset := step * 0.5 if k % 2 == 1 else 0.0
		for i in n:
			var a := float(i) * step + offset
			var out := Vector3(cos(a), 0.0, sin(a))
			var b := Basis(Vector3.UP, out, Vector3(out.z, 0.0, -out.x))
			xforms.append(Transform3D(b, out * (radius + float(k) * flare) + Vector3(0, -float(k) * ROW_GAP, 0)))
	var dome := _dome(head_r, 10 if Detail.high() else 6, 3 if Detail.high() else 1)
	var m := MeshKit.repeated(dome, xforms)
	m.set_meta("tacks", rows * n)
	m.set_meta("lathe_radius", radius + maxf(float(rows - 1) * flare, 0.0) + head_r * 0.6)
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[key] = m
	return m


## One tack head along local +Y: a spherical cap of base radius `head_r`,
## `head_r` × 0.6 high, with `sides` round it and `rings` from the top down.
## High carries tangents.
static func _dome(head_r: float, sides: int, rings: int) -> ArrayMesh:
	var cap_h := head_r * 0.6
	var sphere_r := (head_r * head_r + cap_h * cap_h) / (2.0 * cap_h)
	var centre_y := cap_h - sphere_r
	var theta_max := asin(head_r / sphere_r)
	var with_tangents := Detail.high()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tans := PackedFloat32Array()
	var idx := PackedInt32Array()
	for k in rings + 1:
		var th := theta_max * float(k) / float(rings)
		for s in sides + 1:
			var ph := TAU * float(s) / float(sides)
			var nrm := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			verts.append(Vector3(0, centre_y, 0) + nrm * sphere_r)
			norms.append(nrm)
			uvs.append(Vector2(float(s) / float(sides), float(k) / float(rings)))
			if with_tangents:
				tans.append_array([-sin(ph), 0.0, cos(ph), 1.0])
	for k in rings:
		for s in sides:
			var a := k * (sides + 1) + s
			var b := a + sides + 1
			idx.append_array([a, b, a + 1, b, b + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	if with_tangents:
		arrays[Mesh.ARRAY_TANGENT] = tans
	return MeshKit._array_mesh(arrays)
