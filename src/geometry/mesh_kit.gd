class_name MeshKit
## Small procedural mesh helpers. All sizes in metres.


## Surface of revolution around +Y. `profile` points are (radius, y), ordered so
## the surface's outside is on the left of travel (e.g. a top surface runs from
## the axis outward). uv_mode "radial": v = r / r_max; "length": v = distance along profile;
## "metres": v = r / 0.1 (one texture repeat per 10 cm, the same on every size)
## and u in whole repeats of about 10 cm around the widest circle;
## "axial": v = y / 0.01 (one repeat per centimetre along the axis, for threads).
## In High detail the mesh is smoother (Detail.segments) and carries tangents.
## `xz_uv2` also stores each vertex's own (x, z) as UV2, for shaders that work
## by position on the part (cymbal holes) and must keep doing so once merged.
static func lathe(profile: PackedVector2Array, segments: int = 48, uv_mode: String = "radial", xz_uv2 := false) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var tans := PackedFloat32Array()
	var with_tangents := Detail.high()
	var n := profile.size()
	if n < 2:
		return ArrayMesh.new()
	var r_max := 0.0
	var total := 0.0
	for i in n:
		r_max = maxf(r_max, profile[i].x)
		if i > 0:
			total += profile[i - 1].distance_to(profile[i])
	r_max = maxf(r_max, 1e-6)
	total = maxf(total, 1e-6)
	segments = Detail.segments(segments, r_max)
	var seg_n: Array[Vector2] = []
	for i in n - 1:
		var d := profile[i + 1] - profile[i]
		seg_n.append(Vector2(-d.y, d.x).normalized() if d.length() > 1e-9 else Vector2.UP)
	var cs := PackedFloat32Array()
	var sns := PackedFloat32Array()
	for s in segments + 1:
		var ang := TAU * float(s) / float(segments)
		cs.append(cos(ang))
		sns.append(sin(ang))
	var u_repeats := maxf(1.0, roundf(TAU * r_max / 0.1)) if uv_mode == "metres" else 1.0
	var smooth := cos(deg_to_rad(40.0))
	if with_tangents:
		return _lathe_high(profile, segments, uv_mode, seg_n, cs, sns, u_repeats, smooth, r_max, total, xz_uv2)
	var walked := 0.0
	for i in n - 1:
		var a := profile[i]
		var b := profile[i + 1]
		var na := seg_n[i]
		var nb := seg_n[i]
		if i > 0 and seg_n[i - 1].dot(seg_n[i]) > smooth:
			na = (seg_n[i - 1] + seg_n[i]).normalized()
		if i < n - 2 and seg_n[i + 1].dot(seg_n[i]) > smooth:
			nb = (seg_n[i + 1] + seg_n[i]).normalized()
		var va := _lathe_v(uv_mode, a, r_max, walked, total)
		walked += a.distance_to(b)
		var vb := _lathe_v(uv_mode, b, r_max, walked, total)
		# Tangents run around the axis (+u), already at right angles to the
		# normal; the sign makes the binormal follow +v (n × t · dp reduces to
		# n.y·dx − n.x·dy, the same at every angle).
		var dx := b.x - a.x
		var dy := b.y - a.y
		var wa := 1.0 if (vb - va) * (na.y * dx - na.x * dy) >= 0.0 else -1.0
		var wb := 1.0 if (vb - va) * (nb.y * dx - nb.x * dy) >= 0.0 else -1.0
		var base := verts.size()
		for s in segments + 1:
			var c := cs[s]
			var sn := sns[s]
			var u := float(s) / float(segments) * u_repeats
			verts.append(Vector3(a.x * c, a.y, a.x * sn))
			norms.append(Vector3(na.x * c, na.y, na.x * sn))
			uvs.append(Vector2(u, va))
			verts.append(Vector3(b.x * c, b.y, b.x * sn))
			norms.append(Vector3(nb.x * c, nb.y, nb.x * sn))
			uvs.append(Vector2(u, vb))
			if with_tangents:
				tans.append_array([-sn, 0.0, c, wa, -sn, 0.0, c, wb])
		for s in segments:
			var i0 := base + s * 2
			idx.append_array([i0, i0 + 1, i0 + 2, i0 + 1, i0 + 3, i0 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	if with_tangents:
		arrays[Mesh.ARRAY_TANGENT] = tans
	if xz_uv2:
		arrays[Mesh.ARRAY_TEX_UV2] = _xz_of(verts)
	var mesh := _array_mesh(arrays)
	# Planning reads this to treat the shape as a cylinder (ModelShapes).
	mesh.set_meta("lathe_radius", r_max)
	return mesh


## High detail lathe: the same surface as Normal's loop with tangents, but
## one ring of vertices per profile point where the bands either side of it
## agree (point, normal, v and tangent sign), and arrays sized up front.
static func _lathe_high(profile: PackedVector2Array, segments: int, uv_mode: String, seg_n: Array[Vector2],
		cs: PackedFloat32Array, sns: PackedFloat32Array, u_repeats: float, smooth: float, r_max: float, total: float, xz_uv2 := false) -> ArrayMesh:
	var n := profile.size()
	var ring_p := PackedVector2Array()
	var ring_n := PackedVector2Array()
	var ring_v := PackedFloat64Array()  # v is compared exactly: keep it 64-bit
	var ring_w := PackedFloat32Array()
	var band := PackedInt32Array()  # two rings per profile segment
	var walked := 0.0
	for i in n - 1:
		var a := profile[i]
		var b := profile[i + 1]
		var na := seg_n[i]
		var nb := seg_n[i]
		if i > 0 and seg_n[i - 1].dot(seg_n[i]) > smooth:
			na = (seg_n[i - 1] + seg_n[i]).normalized()
		if i < n - 2 and seg_n[i + 1].dot(seg_n[i]) > smooth:
			nb = (seg_n[i + 1] + seg_n[i]).normalized()
		var va := _lathe_v(uv_mode, a, r_max, walked, total)
		walked += a.distance_to(b)
		var vb := _lathe_v(uv_mode, b, r_max, walked, total)
		var dx := b.x - a.x
		var dy := b.y - a.y
		var wa := 1.0 if (vb - va) * (na.y * dx - na.x * dy) >= 0.0 else -1.0
		var wb := 1.0 if (vb - va) * (nb.y * dx - nb.x * dy) >= 0.0 else -1.0
		var last := ring_p.size() - 1
		if last >= 0 and ring_p[last] == a and ring_n[last] == na and ring_v[last] == va and ring_w[last] == wa:
			band.append(last)
		else:
			ring_p.append(a)
			ring_n.append(na)
			ring_v.append(va)
			ring_w.append(wa)
			band.append(last + 1)
		ring_p.append(b)
		ring_n.append(nb)
		ring_v.append(vb)
		ring_w.append(wb)
		band.append(ring_p.size() - 1)
	var row := segments + 1
	var count := ring_p.size() * row
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tans := PackedFloat32Array()
	verts.resize(count)
	norms.resize(count)
	uvs.resize(count)
	tans.resize(count * 4)
	var us := PackedFloat32Array()
	for k in row:
		us.append(float(k) / float(segments) * u_repeats)
	var k := 0
	for r in ring_p.size():
		var p := ring_p[r]
		var nn := ring_n[r]
		var v := ring_v[r]
		var w := ring_w[r]
		for t in row:
			var c := cs[t]
			var sn := sns[t]
			verts[k] = Vector3(p.x * c, p.y, p.x * sn)
			norms[k] = Vector3(nn.x * c, nn.y, nn.x * sn)
			uvs[k] = Vector2(us[t], v)
			var q := k * 4
			tans[q] = -sn
			tans[q + 1] = 0.0
			tans[q + 2] = c
			tans[q + 3] = w
			k += 1
	var idx := PackedInt32Array()
	idx.resize((n - 1) * segments * 6)
	var j := 0
	for i in n - 1:
		var ba := band[i * 2] * row
		var bb := band[i * 2 + 1] * row
		for t in segments:
			idx[j] = ba + t
			idx[j + 1] = bb + t
			idx[j + 2] = ba + t + 1
			idx[j + 3] = bb + t
			idx[j + 4] = bb + t + 1
			idx[j + 5] = ba + t + 1
			j += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_TANGENT] = tans
	if xz_uv2:
		arrays[Mesh.ARRAY_TEX_UV2] = _xz_of(verts)
	var mesh := _array_mesh(arrays)
	return mesh


## Each vertex's (x, z), for UV2.
static func _xz_of(verts: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(verts.size())
	for i in verts.size():
		out[i] = Vector2(verts[i].x, verts[i].z)
	return out


static func _lathe_v(uv_mode: String, p: Vector2, r_max: float, walked: float, total: float) -> float:
	match uv_mode:
		"radial":
			return p.x / r_max
		"metres":
			return p.x / 0.1
		"axial":
			return p.y / 0.01
	return walked / total


static func lathe_instance(profile: PackedVector2Array, mat: Material, segments: int = 48, uv_mode: String = "radial", xz_uv2 := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = lathe(profile, segments, uv_mode, xz_uv2)
	mi.material_override = mat
	return mi


## Closed lathe outline of a rectangle with rounded corners in the (radius, y)
## plane: radii i..o, heights b..t, corner radius k (30° steps, so the lathe
## shades the corners smooth). Clockwise, so its outside faces out.
static func rounded_outline(i: float, o: float, b: float, t: float, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [[Vector2(o - k, t - k), 0.0], [Vector2(o - k, b + k), 90.0], [Vector2(i + k, b + k), 180.0], [Vector2(i + k, t - k), 270.0]]
	for c in corners:
		for step in 4:
			var a := deg_to_rad(c[1] + step * 30.0)
			out.append(c[0] + Vector2(sin(a), cos(a)) * k)
	out.append(out[0])
	return out


## A flat oval disc along +Y, centred: half-widths ax (x) and az (z), with
## true normals and tangents (a scaled cylinder's would skew once merged).
static func oval_disc(ax: float, az: float, thick: float, mat: Material, segments: int = 32) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var ht := thick * 0.5
	for cap in [1.0, -1.0]:
		var base := verts.size()
		verts.append(Vector3(0, cap * ht, 0))
		uvs.append(Vector2(0.5, 0.5))
		for s in segments + 1:
			var a := TAU * float(s) / float(segments)
			verts.append(Vector3(ax * cos(a), cap * ht, az * sin(a)))
			uvs.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
		for i in segments + 2:
			norms.append(Vector3(0, cap, 0))
			tans.append_array([1.0, 0.0, 0.0, 1.0])
		for s in segments:
			if cap > 0.0:
				idx.append_array([base + 1 + s, base + 2 + s, base])
			else:
				idx.append_array([base + 2 + s, base + 1 + s, base])
	var base := verts.size()
	for s in segments + 1:
		var a := TAU * float(s) / float(segments)
		var n := Vector3(cos(a) / ax, 0, sin(a) / az).normalized()
		var t := Vector3(-ax * sin(a), 0, az * cos(a)).normalized()
		for y in [ht, -ht]:
			verts.append(Vector3(ax * cos(a), y, az * sin(a)))
			norms.append(n)
			tans.append_array([t.x, t.y, t.z, 1.0])
			uvs.append(Vector2(float(s) / float(segments), 0.0 if y > 0.0 else 1.0))
	for s in segments:
		var i0 := base + s * 2
		idx.append_array([i0, i0 + 1, i0 + 2, i0 + 1, i0 + 3, i0 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _array_mesh(arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


## A surface P(u, v) = f.call(u, v) for u, v in 0..1 on an nu × nv grid, with
## normals and tangents from its own slopes and UVs (u, v). Its outside is the
## side dP/du × dP/dv points to; `flip` turns it round. Where a row collapses
## to a point (a cone's tip), it borrows the normals of the row beside it.
## `closed_u` joins u = 1 back to u = 0 smoothly (a loop).
static func surface_grid(f: Callable, nu: int, nv: int, flip := false, closed_u := false) -> ArrayMesh:
	var w := nu + 1
	var pts := PackedVector3Array()
	pts.resize(w * (nv + 1))
	for j in nv + 1:
		for i in w:
			pts[j * w + i] = f.call(float(i) / nu, float(j) / nv)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var bad: Array[int] = []
	for j in nv + 1:
		for i in w:
			var i0 := i - 1
			var i1 := i + 1
			if closed_u:
				i0 = nu - 1 if i == 0 else i - 1
				i1 = 1 if i == nu else i + 1
			var du := pts[j * w + mini(i1, nu)] - pts[j * w + maxi(i0, 0)]
			var dv := pts[mini(j + 1, nv) * w + i] - pts[maxi(j - 1, 0) * w + i]
			var n := du.cross(dv) * (-1.0 if flip else 1.0)
			var t := du.normalized() if du.length() > 1e-12 else Vector3.RIGHT
			if n.length() < 1e-14:
				bad.append(verts.size())
				n = Vector3.UP
			n = n.normalized()
			t = (t - n * t.dot(n)).normalized() if absf(t.dot(n)) < 0.999 else n.cross(Vector3.FORWARD).normalized()
			var s := 1.0 if n.cross(t).dot(dv) >= 0.0 else -1.0
			verts.append(pts[j * w + i])
			norms.append(n)
			tans.append_array([t.x, t.y, t.z, s])
			uvs.append(Vector2(float(i) / nu, float(j) / nv))
	for k in bad:
		var j := k / w
		var from := k + w if j < nv else k - w
		norms[k] = norms[from]
		for c in 4:
			tans[k * 4 + c] = tans[from * 4 + c]
	for j in nv:
		for i in nu:
			var a := j * w + i
			var c := a + w
			if flip:
				idx.append_array([a, a + 1, c, a + 1, c + 1, c])
			else:
				idx.append_array([a, c, a + 1, a + 1, c, c + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _array_mesh(arrays)
	return mesh


## A round wire swept along a path P(u), u in 0..1, as a tube of `wire_r`
## (`sides` around). `closed` joins the ends into a loop.
static func sweep(path: Callable, wire_r: float, steps: int, sides: int = 8, closed := false) -> ArrayMesh:
	var frame := func(u: float) -> Array:
		var e := 0.0005
		var tg: Vector3 = (path.call(minf(u + e, 1.0)) - path.call(maxf(u - e, 0.0))).normalized()
		var up := Vector3.UP if absf(tg.y) < 0.9 else Vector3.RIGHT
		var nn := up.cross(tg).normalized()
		return [nn, tg.cross(nn)]
	var f := func(u: float, v: float) -> Vector3:
		var fr: Array = frame.call(u)
		var a := TAU * v
		return path.call(u) + (fr[0] as Vector3) * (wire_r * cos(a)) + (fr[1] as Vector3) * (wire_r * sin(a))
	# u runs along the wire and v round it, so dP/du × dP/dv points inward.
	return surface_grid(f, steps, Detail.segments(sides, wire_r, false), true, closed)


## A coil spring along +Y from 0 to `height`: `turns` turns of wire `wire_r`
## on a coil of radius `coil_r`.
static func coil(coil_r: float, wire_r: float, height: float, turns: float, sides: int = 6) -> ArrayMesh:
	var path := func(u: float) -> Vector3:
		var a := TAU * turns * u
		return Vector3(coil_r * cos(a), height * u, coil_r * sin(a))
	return sweep(path, wire_r, ceili(turns * 12.0), sides)


## Radius of a lathe outline (radius, y) at height y: the first span that
## reaches y, so draw the outside first.
static func radius_at(profile: PackedVector2Array, y: float) -> float:
	for i in profile.size() - 1:
		var a := profile[i]
		var b := profile[i + 1]
		if (a.y - y) * (b.y - y) <= 0.0 and absf(a.y - b.y) > 1e-9:
			return lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
	return profile[0].x


## A smooth curve through `pts` (centripetal Catmull-Rom, which neither loops
## nor overshoots far): `per_span` points per span, passing through every
## input point (pts[i] is out[i * per_span]).
static func spline(pts: PackedVector3Array, per_span: int) -> PackedVector3Array:
	var n := pts.size()
	if n < 3 or per_span <= 1:
		return pts
	var out := PackedVector3Array()
	for i in n - 1:
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p0 := pts[i - 1] if i > 0 else p1 * 2.0 - p2
		var p3 := pts[i + 2] if i + 2 < n else p2 * 2.0 - p1
		for k in per_span:
			out.append(_catmull(p0, p1, p2, p3, float(k) / per_span))
	out.append(pts[n - 1])
	return out


## A lathe profile smoothed the same way (see spline).
static func spline_2d(pts: PackedVector2Array, per_span: int) -> PackedVector2Array:
	var p3 := PackedVector3Array()
	for p in pts:
		p3.append(Vector3(p.x, p.y, 0))
	var out := PackedVector2Array()
	for p in spline(p3, per_span):
		out.append(Vector2(p.x, p.y))
	return out


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t1 := maxf(sqrt(p0.distance_to(p1)), 1e-5)
	var t2 := t1 + maxf(sqrt(p1.distance_to(p2)), 1e-5)
	var t3 := t2 + maxf(sqrt(p2.distance_to(p3)), 1e-5)
	var tt := lerpf(t1, t2, t)
	var a1 := p0 * ((t1 - tt) / t1) + p1 * (tt / t1)
	var a2 := p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - tt) / t2) + a2 * (tt / t2)
	var b2 := a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1))
	return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1))


## A round tube of `radius` along the polyline `pts` (open ends). Each ring is
## carried along from the one before it (parallel transport), so the tube
## never twists, wherever the path turns.
static func tube_path(pts: PackedVector3Array, radius: float, sides: int = 8) -> ArrayMesh:
	var n := pts.size()
	var k := Detail.segments(sides, radius, false)
	var w := k + 1
	var tg: Array[Vector3] = []
	for i in n:
		var d := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		tg.append(d.normalized() if d.length() > 1e-9 else (tg[i - 1] if i > 0 else Vector3.UP))
	var up := Vector3.UP if absf(tg[0].y) < 0.9 else Vector3.RIGHT
	var nrm := up.cross(tg[0]).normalized()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	verts.resize(n * w)
	norms.resize(n * w)
	tans.resize(n * w * 4)
	uvs.resize(n * w)
	var walked := 0.0
	for i in n:
		if i > 0:
			var axis := tg[i - 1].cross(tg[i])
			if axis.length() > 1e-9:
				nrm = nrm.rotated(axis.normalized(), tg[i - 1].angle_to(tg[i]))
			nrm = (nrm - tg[i] * nrm.dot(tg[i])).normalized()
			walked += pts[i - 1].distance_to(pts[i])
		var bin := tg[i].cross(nrm)
		for j in w:
			var a := TAU * float(j) / float(k)
			var dir := nrm * cos(a) + bin * sin(a)
			var q := i * w + j
			verts[q] = pts[i] + dir * radius
			norms[q] = dir
			# Tangent along the path; n × t runs back round the tube against v,
			# so the sign is -1.
			tans[q * 4] = tg[i].x
			tans[q * 4 + 1] = tg[i].y
			tans[q * 4 + 2] = tg[i].z
			tans[q * 4 + 3] = -1.0
			uvs[q] = Vector2(walked / 0.01, float(j) / float(k))
	var idx := PackedInt32Array()
	idx.resize((n - 1) * k * 6)
	var c := 0
	for i in n - 1:
		for j in k:
			var a0 := i * w + j
			var u1 := a0 + w
			# u runs along the path and v round it, so dP/du × dP/dv points in: flip.
			for q in [a0, u1, a0 + 1, u1, u1 + 1, a0 + 1]:
				idx[c] = q
				c += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _array_mesh(arrays)
	return mesh


## A box of `size`, centred, with its edges and corners rounded to `radius`
## (quarter-circles of `steps` steps): exact normals, flat faces.
static func rounded_box(size: Vector3, radius: float, steps: int = 3) -> ArrayMesh:
	var h := size * 0.5
	var r := minf(radius, minf(h.x, minf(h.y, h.z)) * 0.999)
	var inner := h - Vector3.ONE * r
	# Grid lines along each axis: the flat span plus `steps` around each edge,
	# spaced so the rounded part turns in equal angles.
	var lines := func(half: float, in_: float) -> PackedFloat32Array:
		var l := PackedFloat32Array()
		for s in steps + 1:
			l.append(-(in_ + r * tan(PI * 0.25 * float(steps - s) / steps)))
		for s in steps + 1:
			l.append(in_ + r * tan(PI * 0.25 * float(s) / steps))
		return l
	var lx: PackedFloat32Array = lines.call(h.x, inner.x)
	var ly: PackedFloat32Array = lines.call(h.y, inner.y)
	var lz: PackedFloat32Array = lines.call(h.z, inner.z)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	# Each face: its normal axis, then axes U and V with U × V = the normal.
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	var axis_lines := [lx, ly, lz]
	for f in faces:
		var nax: Vector3 = f[0]
		var uax: Vector3 = f[1]
		var vax: Vector3 = f[2]
		var lu: PackedFloat32Array = axis_lines[_axis_of(uax)]
		var lv: PackedFloat32Array = axis_lines[_axis_of(vax)]
		var base := verts.size()
		var face_d := absf(h[_axis_of(nax)])
		for j in lv.size():
			for i in lu.size():
				var q := nax * face_d + uax * lu[i] + vax * lv[j]
				var cl := q.clamp(-inner, inner)
				var d := q - cl
				var nn := d.normalized() if d.length() > 1e-9 else nax
				verts.append(cl + nn * r)
				norms.append(nn)
				var t := uax - nn * uax.dot(nn)
				t = t.normalized() if t.length() > 1e-6 else vax.cross(nn).normalized()
				tans.append_array([t.x, t.y, t.z, 1.0])
				uvs.append(Vector2(lu[i], lv[j]) / 0.1)
		var row := lu.size()
		for j in lv.size() - 1:
			for i in row - 1:
				var a := base + j * row + i
				var c := a + row
				idx.append_array([a, c, a + 1, a + 1, c, c + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _array_mesh(arrays)
	return mesh


## A block bent round +Y: radii r0..r1, heights y0..y1, from angle a0 to a1
## (radians; angle 0 points to +Z, as sin, 0, cos), `steps` along the arc.
## Hard edges; curved faces shade round.
static func arc_block(r0: float, r1: float, y0: float, y1: float, a0: float, a1: float, steps: int = 8) -> ArrayMesh:
	var quads: Array = []
	var d := func(a: float) -> Vector3: return Vector3(sin(a), 0, cos(a))
	for k in steps:
		var aa := lerpf(a0, a1, float(k) / steps)
		var ab := lerpf(a0, a1, float(k + 1) / steps)
		var da: Vector3 = d.call(aa)
		var db: Vector3 = d.call(ab)
		var up := Vector3.UP
		quads.append([da * r1 + up * y0, db * r1 + up * y0, db * r1 + up * y1, da * r1 + up * y1, da, db, db, da])
		quads.append([da * r0 + up * y0, da * r0 + up * y1, db * r0 + up * y1, db * r0 + up * y0, -da, -da, -db, -db])
		quads.append([da * r0 + up * y1, da * r1 + up * y1, db * r1 + up * y1, db * r0 + up * y1, up, up, up, up])
		quads.append([da * r0 + up * y0, db * r0 + up * y0, db * r1 + up * y0, da * r1 + up * y0, -up, -up, -up, -up])
	for e in [[a0, -1.0], [a1, 1.0]]:
		var de: Vector3 = d.call(e[0])
		var n := Vector3(de.z, 0, -de.x) * float(e[1])
		quads.append([de * r0 + Vector3.UP * y0, de * r1 + Vector3.UP * y0, de * r1 + Vector3.UP * y1, de * r0 + Vector3.UP * y1, n, n, n, n])
	return quads_mesh(quads)


## A mesh of quads, each [p0, p1, p2, p3, n0, n1, n2, n3] round its edge; each
## is wound so its front faces the way its normals point.
static func quads_mesh(quads: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for q in quads:
		var base := verts.size()
		var n_avg: Vector3 = (q[4] as Vector3) + (q[5] as Vector3) + (q[6] as Vector3) + (q[7] as Vector3)
		var along: Vector3 = (q[1] as Vector3) - (q[0] as Vector3)
		for k in 4:
			var n: Vector3 = (q[4 + k] as Vector3).normalized()
			var t := (along - n * along.dot(n)).normalized()
			verts.append(q[k])
			norms.append(n)
			tans.append_array([t.x, t.y, t.z, 1.0])
		uvs.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		var g := ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3))
		if g.dot(n_avg) > 0.0:
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _array_mesh(arrays)
	return mesh


static func _axis_of(v: Vector3) -> int:
	return 0 if absf(v.x) > 0.5 else (1 if absf(v.y) > 0.5 else 2)


## One shared mesh per key, made by `make` the first time it is asked for
## (for High detail parts repeated many times: buttons, jingles, screws).
static var _shared_meshes: Dictionary = {}


static func shared(key: String, make: Callable) -> Mesh:
	if not _shared_meshes.has(key):
		_shared_meshes[key] = make.call()
	return _shared_meshes[key]


## One triangle surface holding a copy of `mesh`'s first surface at each of
## `xforms` (rigid transforms): many small repeated parts (tacks) as one
## mesh. Keeps the "tangents" meta when `mesh` has it.
static func repeated(mesh: Mesh, xforms: Array[Transform3D]) -> ArrayMesh:
	var src := mesh.surface_get_arrays(0)
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sn = src[Mesh.ARRAY_NORMAL]
	var st = src[Mesh.ARRAY_TANGENT]
	var su = src[Mesh.ARRAY_TEX_UV]
	var si = src[Mesh.ARRAY_INDEX]
	var count := sv.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for xf in xforms:
		var base := verts.size()
		for i in count:
			verts.append(xf * sv[i])
			if sn != null:
				norms.append((xf.basis * (sn as PackedVector3Array)[i]).normalized())
			if st != null:
				var t := xf.basis * Vector3(st[i * 4], st[i * 4 + 1], st[i * 4 + 2])
				tans.append_array([t.x, t.y, t.z, st[i * 4 + 3]])
			if su != null:
				uvs.append((su as PackedVector2Array)[i])
		if si != null:
			for j in (si as PackedInt32Array):
				idx.append(base + j)
		else:
			for j in count:
				idx.append(base + j)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	if sn != null:
		arrays[Mesh.ARRAY_NORMAL] = norms
	if st != null:
		arrays[Mesh.ARRAY_TANGENT] = tans
	if su != null:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if mesh.has_meta("tangents"):
		out.set_meta("tangents", true)
	return out


## A mesh instance of `mesh` with `mat`.
static func instance(mesh: Mesh, mat: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	return mi


## A solid rod along +Y, centred, with "axial" UVs (v = 1 per cm along it),
## for threaded parts. Share one mesh between rods of the same size.
static func rod_mesh(length: float, radius: float, segments: int = 8) -> ArrayMesh:
	var hl := length * 0.5
	return lathe(PackedVector2Array([Vector2(0, hl), Vector2(radius, hl), Vector2(radius, -hl), Vector2(0, -hl)]), segments, "axial")


## `mesh`, built along +Y and centred, placed to run from a to b.
static func along(mesh: Mesh, a: Vector3, b: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	var dir := (b - a).normalized() if a.distance_to(b) > 1e-6 else Vector3.UP
	mi.transform = Transform3D(Socket.frame(Vector3.ZERO, dir).basis, (a + b) * 0.5)
	return mi


## A solid rod from a to b.
static func tube(a: Vector3, b: Vector3, radius: float, mat: Material, segments: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var length := a.distance_to(b)
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = maxf(length, 1e-4)
	cm.radial_segments = Detail.segments(segments, radius, false)
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	var dir := (b - a).normalized() if length > 1e-6 else Vector3.UP
	mi.transform = Transform3D(Socket.frame(Vector3.ZERO, dir).basis, (a + b) * 0.5)
	return mi


static func cylinder(radius: float, height: float, mat: Material, segments: int = 32) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = Detail.segments(segments, radius)
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	return mi


## A torus lying in the XZ plane.
static func ring(radius: float, tube_radius: float, mat: Material, segments: int = 48) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - tube_radius
	tm.outer_radius = radius + tube_radius
	tm.rings = Detail.segments(segments, radius)
	tm.ring_segments = Detail.segments(8, tube_radius, false)
	mi.mesh = tm
	mi.material_override = mat
	return mi


static func box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi


static func sphere(radius: float, mat: Material, segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	var seg := Detail.segments(segments, radius)
	sm.radial_segments = seg
	sm.rings = maxi(4, seg / 2)
	mi.mesh = sm
	mi.material_override = mat
	return mi


static func capsule(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(height, radius * 2.0)
	cm.radial_segments = Detail.segments(12, radius, false)
	cm.rings = 8 if Detail.high() else 4
	mi.mesh = cm
	mi.material_override = mat
	return mi


## Adds `child` to `parent` at `xf` and returns the child.
static func put(parent: Node3D, child: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> Node3D:
	child.transform = xf * child.transform
	parent.add_child(child)
	return child


static func at(pos: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, pos)


## Union of the mesh bounds under `root`, in `root`'s own space (headless-safe).
static func aabb_of(root: Node3D) -> AABB:
	var acc := {"box": AABB(), "has": false}
	for c in root.get_children():
		if c is Node3D:
			_walk(c, (c as Node3D).transform, acc)
	_add_mesh(root, Transform3D.IDENTITY, acc)
	return acc["box"]


## Like aabb_of, but includes the node's own transform.
static func aabb_of_node(n: Node3D) -> AABB:
	var acc := {"box": AABB(), "has": false}
	_walk(n, n.transform, acc)
	return acc["box"]


static func _walk(n: Node3D, xf: Transform3D, acc: Dictionary) -> void:
	_add_mesh(n, xf, acc)
	for c in n.get_children():
		if c is Node3D:
			_walk(c, xf * (c as Node3D).transform, acc)


static func _add_mesh(n: Node, xf: Transform3D, acc: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		var b: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		if acc["has"]:
			acc["box"] = (acc["box"] as AABB).merge(b)
		else:
			acc["box"] = b
			acc["has"] = true


## An ArrayMesh of `arrays`, marked "tangents" when they carry their own so
## MeshMerge keeps those instead of making new ones.
static func _array_mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if arrays[Mesh.ARRAY_TANGENT] != null:
		mesh.set_meta("tangents", true)
	return mesh
