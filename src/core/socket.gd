class_name Socket
extends RefCounted
## A named attachment point on a part, in the part's local space.
## Point sockets have one fixed frame; tube sockets are polylines whose frame
## depends on `along` (0..1 by arc length). A drum hoop is a tube bent into a
## ring: `along` goes once round it. Mounted parts align their +Y with the
## socket axis (the frame's Y) and spin about it.

const CYMBAL_POST := "cymbal-post"
const HIHAT := "hihat"
const TOM_POST := "tom-post"
const SNARE_BASKET := "snare-basket"
const TUBE := "tube"
const CLAMP_OUT := "clamp-out"
const BASS_DRUM_MOUNT := "bass-drum-mount"
const PEDAL_HOOP := "pedal-hoop"
const PERCUSSION_POST := "percussion-post"
const GONG_HANG := "gong-hang"
const HOOP := "drum-hoop"
const MIC_CLIP := "mic-clip"
const KINDS := [CYMBAL_POST, HIHAT, TOM_POST, SNARE_BASKET, TUBE, CLAMP_OUT, BASS_DRUM_MOUNT, PEDAL_HOOP, PERCUSSION_POST, GONG_HANG, HOOP, MIC_CLIP]

const HOOP_SEGMENTS := 48

var id: String = ""
var kind: String = ""
var label: String = ""
var capacity: int = 1  # -1 = unlimited
var mirror_id: String = ""
var radius: float = 0.0  # of the tube, or of a hoop's ring
var _frame: Transform3D = Transform3D.IDENTITY
var _points: PackedVector3Array = PackedVector3Array()
var _length: float = 0.0


static func at(p_id: String, p_kind: String, p_label: String, origin: Vector3, axis: Vector3, p_capacity: int = 1) -> Socket:
	var s := Socket.new()
	s.id = p_id
	s.kind = p_kind
	s.label = p_label
	s.capacity = p_capacity
	s._frame = frame(origin, axis)
	return s


static func tube(p_id: String, p_label: String, points: PackedVector3Array, p_radius: float) -> Socket:
	var s := Socket.new()
	s.id = p_id
	s.kind = TUBE
	s.label = p_label
	s.capacity = -1
	s.radius = p_radius
	s._points = points
	for i in range(1, points.size()):
		s._length += points[i - 1].distance_to(points[i])
	return s


## The ring of a drum's counter-hoop, about `up` through `centre`. `along` is
## the angle round it (1 = a full turn), from the frame's +Z toward its +X; a
## mounted part's +Y is `up` and its +Z points out from the ring.
static func hoop(p_id: String, p_label: String, centre: Vector3, p_radius: float, up: Vector3 = Vector3.UP) -> Socket:
	var s := Socket.new()
	s.id = p_id
	s.kind = HOOP
	s.label = p_label
	s.capacity = -1
	s.radius = p_radius
	s._frame = frame(centre, up)
	s._length = TAU * p_radius
	for i in HOOP_SEGMENTS + 1:
		s._points.append(s.pose(float(i) / HOOP_SEGMENTS).origin)
	return s


func with_mirror(other_id: String) -> Socket:
	mirror_id = other_id
	return self


## A tube or a hoop: a socket a part can sit anywhere along.
func is_tube() -> bool:
	return kind == TUBE or kind == HOOP


func length() -> float:
	return _length


func points() -> PackedVector3Array:
	return _points


func pose(along: float) -> Transform3D:
	if not is_tube():
		return _frame
	if kind == HOOP:
		var out := _frame.basis.z.rotated(_frame.basis.y, along * TAU)
		return Transform3D(Basis(_frame.basis.y.cross(out), _frame.basis.y, out), _frame.origin + out * radius)
	if _points.size() < 2 or _length <= 0.0:
		return frame(_points[0] if _points.size() > 0 else Vector3.ZERO, Vector3.UP)
	var target := clampf(along, 0.0, 1.0) * _length
	var walked := 0.0
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var seg := a.distance_to(b)
		if seg <= 0.0:
			continue
		if walked + seg >= target - 1e-9 or i == _points.size() - 1:
			var t := clampf((target - walked) / seg, 0.0, 1.0)
			return frame(a.lerp(b, t), b - a)
		walked += seg
	return frame(_points[_points.size() - 1], _points[_points.size() - 1] - _points[_points.size() - 2])


## The socket frame rule: Y along `axis`; Z is local +Z projected onto the plane
## across the axis (or +Y projected, when the axis runs along Z); X = Y × Z.
static func frame(origin: Vector3, axis: Vector3) -> Transform3D:
	var y := axis.normalized()
	var zr := Vector3(0, 0, 1) - y * y.z
	if zr.length() < 1e-3:
		zr = Vector3(0, 1, 0) - y * y.y
	var z := zr.normalized()
	var x := y.cross(z).normalized()
	z = x.cross(y)
	return Transform3D(Basis(x, y, z), origin)
