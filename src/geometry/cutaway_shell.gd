class_name CutawayShell
## A single-headed drum's shell scooped away at its open bottom on one side, as
## on marching tenors: full depth on the side away from the cut, losing CUT of
## its depth at the middle of the cut. Axis +Y, centred, top edge at +h/2, the
## same size as DrumShell's shell, so DrumShell's head, hoop and lugs fit it.
## Meshes are drawn with the cut toward −Z and turned to face `out`, so drums
## of one size share them.

const CUT := 0.45


## The bottom edge's height at angle `phi` round the axis from the cut's middle.
static func bottom_y(h: float, phi: float) -> float:
	var c := maxf(0.0, cos(phi))
	return -h * 0.5 + CUT * h * c * c


## Adds "Shell" (outside), "Interior" (inside), "CutEdge" (the band along the
## cut, rounded in High) and "BearingEdge" (the top rim) to `root`.
static func add(root: Node3D, diameter_in: float, depth_in: float, out: Vector3, shell_mat: Material) -> void:
	var r := Units.to_m(diameter_in, "in") * 0.5
	var h := Units.to_m(depth_in, "in")
	var wall := clampf(r * 0.04, 0.004, 0.009)
	var ro := r - 0.0015
	var ri := r - wall
	var high := Detail.high()
	var key := "cutaway:%.4f:%.4f:%s" % [r, h, "high" if high else "normal"]
	var turn := Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), Vector3.ZERO)
	var outside := MeshKit.instance(MeshKit.shared(key + ":out", func() -> Mesh: return _round(_wall(ro, h, high, false), ro)), shell_mat, turn)
	outside.name = "Shell"
	root.add_child(outside)
	var inside_mat: Material = Pbr.surface("shell_interior") if high else shell_mat
	var inside := MeshKit.instance(MeshKit.shared(key + ":in", func() -> Mesh: return _round(_wall(ri, h, high, true), ri)), inside_mat, turn)
	inside.name = "Interior"
	root.add_child(Detail.tag(inside, "shell_interior") if high else inside)
	var edge := MeshKit.instance(MeshKit.shared(key + ":edge", func() -> Mesh: return _round(_edge(ro, ri, h, high), ro)), shell_mat, turn)
	edge.name = "CutEdge"
	root.add_child(edge)
	var top := MeshKit.instance(MeshKit.shared(key + ":top", func() -> Mesh: return _round(_top(ro, ri, h, high), ro)), shell_mat, turn)
	top.name = "BearingEdge"
	root.add_child(top)


## Marks `mesh` as round about its axis at `radius`, so the overlap guard
## sees a cylinder there (ModelShapes reads "lathe_radius"), not a box.
static func _round(mesh: Mesh, radius: float) -> Mesh:
	mesh.set_meta("lathe_radius", radius)
	return mesh


## Angle round the axis from the cut's middle (−Z) of the point at a = TAU·u.
static func _phi(a: float) -> float:
	return acos(clampf(-cos(a), -1.0, 1.0))


static func _around(high: bool) -> int:
	return 96 if high else 48


## A wall at `radius` from the cut bottom edge up to +h/2; `inner` faces in.
static func _wall(radius: float, h: float, high: bool, inner: bool) -> Mesh:
	var f := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		return Vector3(radius * sin(a), lerpf(bottom_y(h, _phi(a)), h * 0.5, v), radius * cos(a))
	return MeshKit.surface_grid(f, _around(high), 2 if high else 1, inner, true)


## The band along the cut edge from the outside to the inside: flat in Normal,
## a half-round in High.
static func _edge(ro: float, ri: float, h: float, high: bool) -> Mesh:
	var mid := (ro + ri) * 0.5
	var half := (ro - ri) * 0.5
	var f := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var y := bottom_y(h, _phi(a))
		var rho := lerpf(ro, ri, v)
		if high:
			var t := PI * v
			rho = mid + half * cos(t)
			y -= half * sin(t)
		return Vector3(rho * sin(a), y, rho * cos(a))
	return MeshKit.surface_grid(f, _around(high), 6 if high else 1, true, true)


## The top rim between the walls, under the head.
static func _top(ro: float, ri: float, h: float, high: bool) -> Mesh:
	var f := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rho := lerpf(ro, ri, v)
		return Vector3(rho * sin(a), h * 0.5, rho * cos(a))
	return MeshKit.surface_grid(f, _around(high), 1, false, true)
