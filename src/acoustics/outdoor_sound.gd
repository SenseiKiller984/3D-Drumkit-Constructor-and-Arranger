class_name OutdoorSound
## How the kit sounds outdoors, for the Room tab (RoomAnalysis.compute hands
## over to it on the Outdoor setting): no room to ring or boom, so only how
## loud the kit is where it's heard, what the roof canopy bounces back, the
## mics verdict and the tip.
##
## In open air the level falls 6 dB each time the distance doubles, from the
## kit's level at 1 m for how hard it's played (RoomAnalysis.PLAYING_DB),
## out of the middle of its strike points. The canopy's roof and the scrim on
## its back wall each bounce some of it back: each is an image source, the
## kit mirrored in the surface's plane, sending back the surface's SHARE. An
## image counts for a listener on the kit's side of the plane whose line from
## the image crosses the plane inside the surface, so a finite roof bounces
## onto the stage and the front of the crowd but not far out. A listener
## hears the direct sound and every image that counts there, summed as
## energy.

## The share of the sound each surface sends back: the roof's PVC and each
## scrim kind (ScrimWall.KINDS).
const SHARE := {"roof": 0.90, "mesh": 0.15, "solid": 0.95, "drape": 0.35}
## A bounce adding less than this (dB) at the ears reads "under 0.1 dB":
## to one decimal it would read 0.0.
const SMALL_DB := 0.05
## A solid back wall adding this much (dB) or more at the ears gets the tip.
## One bounce can add at most 10·log10(1 + share), 2.9 dB for a solid wall
## (an image is always further from a listener on the kit's side than the
## kit is), so the tip comes at a rise the drummer hears: about 1 dB, with
## their back half a metre or so from the wall.
const TIP_DB := 1.0
const NO_WALLS := "Outdoors: no walls to ring or boom"
const BOUNCES := "What the stage bounces back"
const OPEN_AIR := "Open air: nothing bounces back."
## The note under the results outdoors (indoors RoomAnalysis.ESTIMATES).
const ESTIMATES := "Estimates from standard formulas, not a measurement."
## Metres of slack round a surface's edges, for an image on its edge.
const EDGE := 1e-6


## The level (dB) `d` metres from a source of `at_1m` dB at 1 m, in open
## air; never louder than at 1 m.
static func level(at_1m: float, d: float) -> float:
	return at_1m - 20.0 * _log10(maxf(d, 1.0))


## Everything the Room tab shows outdoors:
## {"enabled": true, "outdoor": true, "has_kit",
##  "levels": [{"name", "db", "distance"}] at the drummer's ears and in the
##   crowd ("Front row", "Middle", "Back row"), distances from the kit,
##  "bounces": [{"text", "db"}] what the roof and the back wall add at the
##   louder ear, one line each that bounces back there however little it
##   sends, or the one line OPEN_AIR when neither does,
##  "verdict": {"title", "lines"},
##  "tips": [{"kind", "text", "spot": {}, "add": {}, "changes"}]}.
## With no kit, no levels, bounces, verdict or tips.
static func analyze(doc: Dictionary, world: Dictionary) -> Dictionary:
	var out := {"enabled": true, "outdoor": true, "has_kit": false, "levels": [], "bounces": [], "verdict": {}, "tips": []}
	var points := RoomModel.sources(doc, world)
	if points.is_empty():
		return out
	out["has_kit"] = true
	var env: Dictionary = doc["environment"]
	var src := _centroid(points)
	var playing: String = env["room"].get("playing", "medium")
	var at_1m: float = RoomAnalysis.PLAYING_DB.get(playing, RoomAnalysis.PLAYING_DB["medium"])
	var surfaces := _surfaces(doc, world)
	var ears := RoomModel.ears(doc, world)
	# The crowd stands straight out in front of the kit, from the stage's
	# front edge (z = 0 with no stage tops); -Z is the audience.
	var front := StageSurface.outline({"surface": env.get("surface", [])}, ["the stage"]).position.z
	var crowd := float(env.get("outdoor", {}).get("crowd", 30.0))
	var first := front - RoomModel.FRONT_ROW
	var last := front - crowd
	var listeners := [
		["Left ear", ears[0]],
		["Right ear", ears[1]],
		["Front row", Vector3(src.x, RoomModel.STANDING_EARS, first)],
		["Middle", Vector3(src.x, RoomModel.STANDING_EARS, (first + last) * 0.5)],
		["Back row", Vector3(src.x, RoomModel.STANDING_EARS, last)],
	]
	var heard := []
	for l in listeners:
		var at: Vector3 = l[1]
		var e := _heard(at_1m, src, at, surfaces)
		heard.append(e)
		out["levels"].append({"name": l[0], "db": roundi(_db(e["total"])), "distance": at.distance_to(src)})
	# The bounces at the louder ear.
	var ear: Dictionary = heard[0] if heard[0]["total"] >= heard[1]["total"] else heard[1]
	var bounces := []
	var tips := []
	for i in surfaces.size():
		var s: Dictionary = surfaces[i]
		if float(ear["images"][i]) <= 0.0:
			continue
		var adds := _db((ear["direct"] + ear["images"][i]) / ear["direct"])
		var what := "The roof" if s["kind"] == "roof" else "The %s back wall" % s["kind"]
		var much := "under 0.1" if adds < SMALL_DB else "%.1f" % adds
		bounces.append({"text": "%s adds %s dB at your ears." % [what, much], "db": adds})
		if s["kind"] == "solid" and adds >= TIP_DB:
			tips.append({"kind": "outdoor_back_wall",
				"text": "The solid back wall adds %.1f dB at your ears. A drape or a mesh scrim there would soak most of it up." % adds,
				"spot": {}, "add": {}, "changes": [{"id": s["id"], "params": {"kind": "drape"}}]})
	if bounces.is_empty():
		bounces.append({"text": OPEN_AIR, "db": 0.0})
	out["bounces"] = bounces
	out["tips"] = tips
	var levels: Array = out["levels"]
	out["verdict"] = verdict(levels[-1], maxi(levels[0]["db"], levels[1]["db"]), playing, doc.get("units", "in"))
	return out


## The mics verdict from the back row's level ({"db", "distance"}): mics
## when it is under a live band's level (RoomAnalysis.LIVE_DB), with its
## line as indoors, and hearing protection when the louder ear, `ears_db`,
## is at RoomAnalysis.PROTECTION_DB or over.
static func verdict(back: Dictionary, ears_db: int, playing: String, units: String) -> Dictionary:
	var lines := ["Back row: %d dB at %s, playing %s." % [back["db"], Units.format_distance(back["distance"], units), playing.to_lower()]]
	if ears_db >= RoomAnalysis.PROTECTION_DB:
		lines.append("Wear hearing protection")
	return {"title": "Mics needed" if int(back["db"]) < RoomAnalysis.LIVE_DB else "Loud enough on its own", "lines": lines}


## The surfaces that bounce sound back: the kit's roof canopy's roof, then
## the scrim on its back wall, each {"kind" ("roof" or the scrim's kind),
## "id", "frame", "rect", "share"}. A surface's plane is its frame's local
## z = 0, and it covers `rect` across that plane's (x, y). The roof is the
## canopy's footprint at the clear height plus its truss, turned with it;
## the back wall is its scrim as KitWorld hangs it from the canopy's socket
## (ScrimWall: its top edge's middle at the origin, its width along X,
## hanging down -Y). Side walls let the sound past the crowd, and a backdrop
## on a truss is the indoor hall's.
static func _surfaces(doc: Dictionary, world: Dictionary) -> Array:
	var xforms: Dictionary = world["xforms"]
	var canopy := {}
	for it: Dictionary in doc["items"]:
		if it["type"] == "roof_canopy" and xforms.has(it["id"]):
			canopy = it
			break
	if canopy.is_empty():
		return []
	var p: Dictionary = canopy["params"]
	var w := float(p["width"])
	var d := float(p["depth"])
	# Turned so that the frame's z is the canopy's up.
	var roof := (xforms[canopy["id"]] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, float(p["clear"]) + TrussCommon.SIZE, 0.0))
	var out := [{"kind": "roof", "id": canopy["id"], "frame": roof, "rect": Rect2(-w * 0.5, -d * 0.5, w, d), "share": SHARE["roof"]}]
	for it: Dictionary in doc["items"]:
		var at: Dictionary = it["placement"]
		if it["type"] != "scrim_wall" or at["kind"] != "mount" or at["parent"] != canopy["id"] or at["socket"] != "back_wall" or not xforms.has(it["id"]):
			continue
		var sp: Dictionary = it["params"]
		var kind: String = sp["kind"]
		var sw := float(sp["width"])
		var drop := float(sp["drop"])
		out.append({"kind": kind, "id": it["id"], "frame": xforms[it["id"]], "rect": Rect2(-sw * 0.5, -drop, sw, drop), "share": SHARE.get(kind, SHARE["mesh"])})
		break
	return out


## What a listener at `at` hears of a source at `src` of `at_1m` dB at 1 m,
## as energy (10^(dB/10)): {"direct", "images": one per surface, 0 where it
## doesn't count, "total"}.
static func _heard(at_1m: float, src: Vector3, at: Vector3, surfaces: Array) -> Dictionary:
	var direct := _energy(level(at_1m, at.distance_to(src)))
	var total := direct
	var images := PackedFloat64Array()
	for s: Dictionary in surfaces:
		var d := _image_distance(src, at, s["frame"], s["rect"])
		var e := 0.0 if d < 0.0 else _energy(at_1m + 10.0 * _log10(float(s["share"])) - 20.0 * _log10(maxf(d, 1.0)))
		images.append(e)
		total += e
	return {"direct": direct, "images": images, "total": total}


## How far the listener at `at` is from the image of `src` in the plane
## z = 0 of `frame`, when that image counts there: `at` is on `src`'s side
## of the plane and the line from the image to it crosses the plane inside
## `rect`. -1 otherwise.
static func _image_distance(src: Vector3, at: Vector3, frame: Transform3D, rect: Rect2) -> float:
	var to_local := frame.affine_inverse()
	var s := to_local * src
	var l := to_local * at
	if s.z * l.z <= 0.0:
		return -1.0
	var image := Vector3(s.x, s.y, -s.z)
	var cross := image.lerp(l, s.z / (s.z + l.z))
	if cross.x < rect.position.x - EDGE or cross.x > rect.end.x + EDGE or cross.y < rect.position.y - EDGE or cross.y > rect.end.y + EDGE:
		return -1.0
	return l.distance_to(image)


static func _centroid(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	return sum / points.size()


static func _energy(db: float) -> float:
	return pow(10.0, db / 10.0)


static func _db(energy: float) -> float:
	return 10.0 * _log10(energy)


static func _log10(x: float) -> float:
	return log(x) / log(10.0)
