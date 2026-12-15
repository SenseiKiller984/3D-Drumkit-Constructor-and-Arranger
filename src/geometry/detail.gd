class_name Detail
## The app-wide model detail level. Part builders read it while building, so
## `PartType.build(params)` keeps its signature; nothing that places a piece
## (sockets, strike points, collision shapes, mount offsets) may read it.

const NORMAL := "normal"
const HIGH := "high"
## Tiny parts (screws, washers, wires…) hide beyond this camera distance, metres.
## Set from the camera presets: the farthest whole-kit view of any starter kit
## is about 7.6 m (Metal, front view, in a 5:4 window), so a mesh built there
## (hidden from TINY_FADE − TINY_FADE_MARGIN on) keeps its tiny parts, with
## about 2 m to spare for bigger kits.
const TINY_FADE := 10.0
## Fade-out band past TINY_FADE; a newly built mesh starts hidden this much nearer.
const TINY_FADE_MARGIN := 0.5

static var level := NORMAL


static func set_level(l: String) -> void:
	level = HIGH if l == HIGH else NORMAL


static func high() -> bool:
	return level == HIGH


## Largest gap, metres, between a High detail circle and the true circle.
const SAGITTA := 0.0001


## Segments around a round shape. Normal: unchanged. High: 1.5× smoother, more
## where a circle would still show facets (gap to the true circle over
## SAGITTA), at most 3×; deliberate polygons (≤ 6 sides, when `polygon_ok`),
## such as a square cowbell or a hex nut, stay.
static func segments(n: int, radius_m: float, polygon_ok := true) -> int:
	if not high() or (polygon_ok and n <= 6):
		return n
	var half := acos(clampf(1.0 - SAGITTA / maxf(radius_m, 1e-6), -1.0, 1.0))
	var n_sag := ceili(PI / maxf(half, 1e-6))
	return clampi(maxi(ceili(n * 1.5), n_sag), n, n * 3)


## Builds a piece at Normal detail whatever the level, for what must not
## depend on it (planning boxes, picking shapes).
static func build_normal(t: PartType, params: Dictionary) -> Node3D:
	var was := level
	level = NORMAL
	var n := t.build(params)
	level = was
	return n


## Marks a High detail sub-part, so tests can count them.
static func tag(n: Node3D, kind: String) -> Node3D:
	n.set_meta("detail_part", kind)
	return n


## Marks a tiny part (and everything under it): no shadow, hidden far away.
static func tiny(n: Node3D) -> Node3D:
	n.set_meta("detail_tiny", true)
	return n


## Number of nodes tagged `kind` under (and including) root.
static func count(root: Node, kind: String) -> int:
	var c := 1 if root.get_meta("detail_part", "") == kind else 0
	for ch in root.get_children():
		c += count(ch, kind)
	return c
