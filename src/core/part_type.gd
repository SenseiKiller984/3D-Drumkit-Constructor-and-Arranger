class_name PartType
extends RefCounted
## Base class for every catalog part. Subclasses set the fields in _init and
## override build(), plus sockets()/strike_points() as needed.
## Local space is metres. Floor parts have their origin at floor level.

var id: String = ""
var name: String = ""
var category: String = ""  # "drums" | "cymbals" | "hardware" | "percussion" | "electronic" | "room"
var subcategory: String = ""
var description: String = ""
var params: Array[ParamDef] = []
var mounts_on: PackedStringArray = PackedStringArray()  # "floor", socket kinds, or room kinds (RoomPieces.MOUNT_KINDS)
var default_holder: String = ""
## Params the default holder gets when it comes along with the piece, so the
## holder fits it (a side snare closes its snare stand's basket).
var holder_params: Dictionary = {}
var in_footprint: bool = true
## A flat piece under the kit (a rug): a drag that starts on it orbits the
## view unless it is already selected, so it never gets in the way.
var background: bool = false


func sockets(_p: Dictionary) -> Array[Socket]:
	return []


func build(_p: Dictionary) -> Node3D:
	push_error("PartType.build() not implemented for '%s'" % id)
	return Node3D.new()


## Applied after the socket frame and spin, e.g. to hang a tom by its bracket.
func mount_offset(_p: Dictionary) -> Transform3D:
	return Transform3D.IDENTITY


## [{id, label, limb ("hand"|"foot"), pos: Vector3, normal: Vector3, ring: float}], local.
func strike_points(_p: Dictionary) -> Array[Dictionary]:
	return []


func parts_label(_p: Dictionary, _display: String) -> String:
	return name


## Local point a cable leaves from, or null.
func cable_anchor(_p: Dictionary) -> Variant:
	return null


func defaults() -> Dictionary:
	return ParamDef.defaults(params)


func param(key: String) -> ParamDef:
	for d in params:
		if d.key == key:
			return d
	return null


func is_floor() -> bool:
	return mounts_on.has("floor")


func socket(p: Dictionary, socket_id: String) -> Socket:
	for s in sockets(p):
		if s.id == socket_id:
			return s
	return null
