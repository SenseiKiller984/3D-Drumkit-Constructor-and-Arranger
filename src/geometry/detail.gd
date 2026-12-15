class_name Detail
## The app-wide model detail level. Part builders read it while building, so
## `PartType.build(params)` keeps its signature; nothing that places a piece
## (sockets, strike points, collision shapes, mount offsets) may read it.

const NORMAL := "normal"
const HIGH := "high"
## Tiny parts (screws, washers, wires…) hide beyond this camera distance, metres.
const TINY_FADE := 6.0

static var level := NORMAL


static func set_level(l: String) -> void:
	level = HIGH if l == HIGH else NORMAL


static func high() -> bool:
	return level == HIGH
