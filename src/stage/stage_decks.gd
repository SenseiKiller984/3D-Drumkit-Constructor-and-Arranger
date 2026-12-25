class_name StageDecks
## Stage decks: the two deck sets' sizes, the grid the stage's sizes snap to,
## where a deck stands, and the leg rules (which legs, which braces) shared by
## the deck, the PA wing and the loading dock.

## Metres between deck joins in each deck set: 1 m, or 4 ft.
const GRID := {"metric": 1.0, "imperial": 1.2192}
## Size id -> {"size": metres along X × along Z with no turn, "label", "set"}.
const SIZES := {
	"2x1": {"size": Vector2(2.0, 1.0), "label": "2 × 1 m", "set": "metric"},
	"1x1": {"size": Vector2(1.0, 1.0), "label": "1 × 1 m", "set": "metric"},
	"2x0.5": {"size": Vector2(2.0, 0.5), "label": "2 × 0.5 m", "set": "metric"},
	"1x0.5": {"size": Vector2(1.0, 0.5), "label": "1 × 0.5 m", "set": "metric"},
	"8x4": {"size": Vector2(2.4384, 1.2192), "label": "8 × 4 ft", "set": "imperial"},
	"4x4": {"size": Vector2(1.2192, 1.2192), "label": "4 × 4 ft", "set": "imperial"},
	"8x2": {"size": Vector2(2.4384, 0.6096), "label": "8 × 2 ft", "set": "imperial"},
	"4x2": {"size": Vector2(1.2192, 0.6096), "label": "4 × 2 ft", "set": "imperial"},
}
## Metres from a deck's top down to the bottom of its frame.
const THICKNESS := 0.10
## The leg rules (metres of leg): shorter than MIN_LEG, no leg; from BRACED,
## a cross brace on each long side; over SCAFFOLD, a scaffold upright with
## braces on all four sides.
const MIN_LEG := 0.02
const BRACED := 1.0
const SCAFFOLD := 1.5
## Leg lengths round up to this step in the parts list (cut to order).
const LEG_STEP := 0.05


## The full deck of a set: 2 × 1 m, or 8 × 4 ft. Anything but "metric" is
## imperial, as a kit's deck set starts.
static func full(deck_set: String) -> String:
	return "2x1" if deck_set == "metric" else "8x4"


## The square fill deck of a set: 1 × 1 m, or 4 × 4 ft.
static func square(deck_set: String) -> String:
	return "1x1" if deck_set == "metric" else "4x4"


## Metres along X × along Z of a deck size with no turn; zero for an unknown id.
static func size_of(size_id: String) -> Vector2:
	return SIZES[size_id]["size"] if SIZES.has(size_id) else Vector2.ZERO


static func grid(deck_set: String) -> float:
	return GRID.get(deck_set, GRID["imperial"])


## The rectangle (XZ) a deck of `size` covers, centred on (x, z) and turned
## by `rot_y` rounded to the nearest quarter turn.
static func footprint(x: float, z: float, rot_y: float, size: Vector2) -> Rect2:
	var s := Vector2(size.y, size.x) if posmod(roundi(rot_y / 90.0), 2) == 1 else size
	return Rect2(x - s.x * 0.5, z - s.y * 0.5, s.x, s.y)


## The footprint (x, z) of `deck`, a stage_deck item on the floor.
static func footprint_of(deck: Dictionary) -> Rect2:
	var p: Dictionary = deck["placement"]
	return footprint(float(p["x"]), float(p["z"]), float(p["rot_y"]), size_of(deck["params"]["size"]))


## The centres (x, z) of a deck `size` (x, z, as it lies) edge to edge beside
## `rect`: past its +X, -X, +Z and -Z sides in turn, each level with `at`
## along that side. A deck's copy goes beside the deck, and a deck a click
## adds beside the stage (StageSnap.click_spots).
static func beside(rect: Rect2, size: Vector2, at: Vector2) -> Array[Vector2]:
	return [Vector2(rect.end.x + size.x * 0.5, at.y), Vector2(rect.position.x - size.x * 0.5, at.y),
		Vector2(at.x, rect.end.y + size.y * 0.5), Vector2(at.x, rect.position.y - size.y * 0.5)]


## `metres` to the nearest whole number of grid steps of `deck_set`, kept to
## the whole steps inside `lo`..`hi`.
static func snap(metres: float, deck_set: String, lo: float, hi: float) -> float:
	return _steps(roundf(metres / grid(deck_set)), deck_set, lo, hi)


## `metres` rounded up to a whole number of grid steps of `deck_set`, kept
## to the whole steps inside `lo`..`hi`.
static func snap_up(metres: float, deck_set: String, lo: float, hi: float) -> float:
	# A hair under a whole step is that step: 7.3152 m is 6 steps of 1.2192.
	return _steps(ceilf(metres / grid(deck_set) - 1e-6), deck_set, lo, hi)


static func _steps(steps: float, deck_set: String, lo: float, hi: float) -> float:
	var g := grid(deck_set)
	return clampf(steps, ceilf(lo / g - 1e-6), floorf(hi / g + 1e-6)) * g


## Metres of leg under a deck whose top is at `height`, standing on `base`:
## from the base up to the bottom of its frame.
static func leg_length(height: float, base: float) -> float:
	return height - THICKNESS - base


## Whether a leg this long is there at all.
static func has_legs(length: float) -> bool:
	return length >= MIN_LEG


## Whether a leg this long is a scaffold upright, braced on all four sides.
static func is_scaffold(length: float) -> bool:
	return length > SCAFFOLD


## The sides of a `size` deck (X × Z) braced for a leg this long: "x" for
## the two sides along X, "z" for the two along Z. The long sides first.
static func braced_sides(length: float, size: Vector2) -> PackedStringArray:
	if not has_legs(length) or length < BRACED - 1e-9:
		return PackedStringArray()
	var long_side := "x" if size.x >= size.y else "z"
	if not is_scaffold(length):
		return PackedStringArray([long_side])
	return PackedStringArray([long_side, "z" if long_side == "x" else "x"])


## The parts-list rows of the four legs and their braces under a `size`
## deck at `height` on `base`: "Deck leg, 110 cm" (or "Scaffold upright, …"),
## each cut to the next 5 cm up, then "Cross brace, 200 cm", one row per
## piece. None when the legs are too short to be there.
static func leg_rows(height: float, base: float, size: Vector2, display: String) -> PackedStringArray:
	var out := PackedStringArray()
	var length := leg_length(height, base)
	if not has_legs(length):
		return out
	var cut := ceilf(length / LEG_STEP - 1e-6) * LEG_STEP
	var leg := "%s, %s" % ["Scaffold upright" if is_scaffold(length) else "Deck leg", Units.format_short(cut, display)]
	for i in 4:
		out.append(leg)
	for side in braced_sides(length, size):
		var brace := "Cross brace, " + Units.format_short(size.x if side == "x" else size.y, display)
		out.append_array([brace, brace])
	return out
