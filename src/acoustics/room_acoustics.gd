class_name RoomAcoustics
## Standard room acoustics formulas. Sizes are Vector3(width x, height y,
## length z) in metres, times in seconds, levels in dB.

## Speed of sound, m/s.
const C := 343.0
const SCHROEDER_MAX := 300.0
## The most modes listed.
const MODE_LIMIT := 200
## Two booms within this share of the lower one pile up.
const CLUSTER := 0.05
## Neighbouring booms further apart than a third of an octave leave a gap.
const GAP_RATIO := pow(2.0, 1.0 / 3.0)


## The room's modes up to f_max as {"freq", "kind", "n"}: axial, then
## tangential, then oblique, each by frequency, at most MODE_LIMIT.
static func modes(size: Vector3, f_max: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in ["axial", "tangential", "oblique"]:
		if out.size() >= MODE_LIMIT:
			break
		var ns: Array[Vector3i] = []
		var fs: Array[float] = []
		match kind:
			"axial":
				_axial(size, f_max, ns, fs)
			"tangential":
				_tangential(size, f_max, ns, fs)
			"oblique":
				_oblique(size, f_max, ns, fs)
		# Sorted by frequency; only the modes kept become dictionaries.
		var freqs := PackedFloat64Array(fs)
		freqs.sort()
		var keep := mini(freqs.size(), MODE_LIMIT - out.size())
		if keep == 0:
			continue
		var by_freq := {}
		for i in ns.size():
			if fs[i] <= freqs[keep - 1]:
				by_freq.get_or_add(fs[i], []).append(ns[i])
		for i in keep:
			out.append({"freq": freqs[i], "kind": kind, "n": by_freq[freqs[i]].pop_front()})
	return out


## The dimension an axial mode runs along, "" for the other kinds.
static func axis_name(n: Vector3i) -> String:
	if n.x > 0 and n.y == 0 and n.z == 0:
		return "width"
	if n.y > 0 and n.x == 0 and n.z == 0:
		return "height"
	if n.z > 0 and n.x == 0 and n.y == 0:
		return "length"
	return ""


## Ringing time of an evenly absorbing room. m is the air's attenuation.
static func eyring(volume: float, area: float, mean_alpha: float, m: float = 0.0) -> float:
	var a := minf(mean_alpha, AcousticMaterials.MAX_ALPHA)
	return 0.161 * volume / (-area * log(1.0 - a) + 4.0 * m * volume)


## Ringing time of an unevenly absorbing room. pairs holds {"area",
## "absorption"} (m² of absorption) for the x, y and z pairs of surfaces.
static func arau_puchades(volume: float, pairs: Array, m: float = 0.0) -> float:
	var total := 0.0
	for p in pairs:
		total += p["area"]
	var t := 1.0
	for p in pairs:
		var area: float = p["area"]
		var mean: float = p["absorption"] / area
		t *= pow(eyring(volume, total, mean, m), area / total)
	return t


## Below this frequency the room's single modes are heard.
static func schroeder(rt: float, volume: float) -> float:
	return minf(2000.0 * sqrt(rt / volume), SCHROEDER_MAX)


## [[f_lo, f_hi], ...] of neighbouring frequencies that pile up.
static func clusters(freqs: PackedFloat64Array) -> Array:
	return _neighbours(freqs, func(lo: float, hi: float) -> bool: return hi - lo <= CLUSTER * lo)


## [[f_lo, f_hi], ...] of neighbouring frequencies with a gap between them.
static func gaps(freqs: PackedFloat64Array) -> Array:
	return _neighbours(freqs, func(lo: float, hi: float) -> bool: return hi / lo > GAP_RATIO)


## p reflected in a plane. normal is a unit vector.
static func mirror(p: Vector3, plane_point: Vector3, normal: Vector3) -> Vector3:
	return p - normal * (2.0 * (p - plane_point).dot(normal))


## Where the sound from source to listener bounces off a plane, or null when
## it can't. normal is a unit vector pointing into the room.
static func bounce_point(source: Vector3, listener: Vector3, plane_point: Vector3, normal: Vector3) -> Variant:
	var ds := (source - plane_point).dot(normal)
	var dl := (listener - plane_point).dot(normal)
	if ds < 0.0 or dl < 0.0 or is_zero_approx(ds + dl):
		return null
	return mirror(source, plane_point, normal).lerp(listener, ds / (ds + dl))


static func room_constant(absorption: float, area: float) -> float:
	return absorption / (1.0 - minf(absorption / area, AcousticMaterials.MAX_ALPHA))


## Level at r metres from a source whose level at 1 m in the open is lp1.
static func level_at(lp1: float, r: float, room_constant: float) -> float:
	var near := maxf(r, 0.1)
	return lp1 + 10.0 * log(1.0 / (near * near) + 16.0 * PI / room_constant) / log(10.0)


## The distance at which direct and reflected sound are equally loud.
static func critical_distance(room_constant: float) -> float:
	return sqrt(room_constant / (16.0 * PI))


## The modes of each kind up to f_max: their numbers into `ns` and their
## frequencies into `fs`.
static func _axial(size: Vector3, f_max: float, ns: Array[Vector3i], fs: Array[float]) -> void:
	for axis in 3:
		var n := Vector3i.ZERO
		n[axis] = 1
		var f := _freq(size, n)
		while f <= f_max:
			ns.append(n)
			fs.append(f)
			n[axis] += 1
			f = _freq(size, n)


## Tangential and oblique modes work _freq out inline, term by term in the
## same order, as there can be thousands of them.
static func _tangential(size: Vector3, f_max: float, ns: Array[Vector3i], fs: Array[float]) -> void:
	for axes in [[0, 1], [0, 2], [1, 2]]:
		var a: int = axes[0]
		var b: int = axes[1]
		var n := Vector3i.ZERO
		n[a] = 1
		while true:
			var qa := float(n[a]) / size[a]
			n[b] = 1
			var qb := float(n[b]) / size[b]
			var f := C * 0.5 * sqrt(qa * qa + qb * qb)
			if f > f_max:
				break
			while f <= f_max:
				ns.append(n)
				fs.append(f)
				n[b] += 1
				qb = float(n[b]) / size[b]
				f = C * 0.5 * sqrt(qa * qa + qb * qb)
			n[a] += 1


static func _oblique(size: Vector3, f_max: float, ns: Array[Vector3i], fs: Array[float]) -> void:
	var x := 1
	while true:
		var qx := float(x) / size.x
		var y := 1
		var qy := 1.0 / size.y
		var qz := 1.0 / size.z
		var row := C * 0.5 * sqrt(qx * qx + qy * qy + qz * qz)
		if row > f_max:
			break
		while row <= f_max:
			var z := 1
			var f := row
			while f <= f_max:
				ns.append(Vector3i(x, y, z))
				fs.append(f)
				z += 1
				qz = float(z) / size.z
				f = C * 0.5 * sqrt(qx * qx + qy * qy + qz * qz)
			y += 1
			qy = float(y) / size.y
			qz = 1.0 / size.z
			row = C * 0.5 * sqrt(qx * qx + qy * qy + qz * qz)
		x += 1


static func _freq(size: Vector3, n: Vector3i) -> float:
	var x := float(n.x) / size.x
	var y := float(n.y) / size.y
	var z := float(n.z) / size.z
	return C * 0.5 * sqrt(x * x + y * y + z * z)


## The neighbouring pairs of the sorted frequencies that match.
static func _neighbours(freqs: PackedFloat64Array, matches: Callable) -> Array:
	var sorted := freqs.duplicate()
	sorted.sort()
	var out := []
	for i in range(1, sorted.size()):
		if matches.call(sorted[i - 1], sorted[i]):
			out.append([sorted[i - 1], sorted[i]])
	return out
