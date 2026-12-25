class_name PartsList
## A shopping list of the kit: one row per distinct piece, grouped by catalog
## category, with labels in the kit's display units.

const CATEGORY_NAMES := {
	"drums": "Drums", "cymbals": "Cymbals", "hardware": "Hardware",
	"percussion": "Percussion", "electronic": "Electronics", "sound": "Sound", "stage": "Stage", "room": "Room",
}
const _INPUT_HEADERS: Array[String] = ["In", "Picks up", "Mic", "Held by", "Cable"]


## Rows `{category, label, qty}`: categories in catalog order, pieces in the
## order they were added, each followed by the parts it brings
## (PartType.parts_extras: a deck's legs and braces), identical labels merged.
## The Sound group ends with the cables, by kind and standard length. `world`
## is KitWorld.compute(doc), worked out here when not given.
static func rows(doc: Dictionary, world: Dictionary = {}) -> Array[Dictionary]:
	var display: String = doc.get("units", "in")
	var by_cat := {}
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		var cat := t.category if t != null else "hardware"
		var label := t.parts_label(it["params"], display) if t != null else str(it["type"])
		_count(by_cat, cat, label)
		if t != null:
			for extra in t.parts_extras(it["params"], display):
				_count(by_cat, cat, extra)
	for label in _cable_labels(doc, world if not world.is_empty() else KitWorld.compute(doc)):
		_count(by_cat, "sound", label)
	var out: Array[Dictionary] = []
	var cats: Array = PartRegistry.CATEGORY_ORDER.duplicate()
	for cat in by_cat:
		if not cats.has(cat):
			cats.append(cat)
	for cat in cats:
		if not by_cat.has(cat):
			continue
		for label in by_cat[cat]["order"]:
			out.append({"category": CATEGORY_NAMES.get(cat, str(cat).capitalize()), "label": label, "qty": by_cat[cat]["qty"][label]})
	return out


static func _count(by_cat: Dictionary, cat: String, label: String) -> void:
	if not by_cat.has(cat):
		by_cat[cat] = {"order": [], "qty": {}}
	var group: Dictionary = by_cat[cat]
	if not group["qty"].has(label):
		group["order"].append(label)
		group["qty"][label] = 0
	group["qty"][label] += 1


## One label per cable to buy: mic cables, then snakes, then the instrument
## cables to and from DI boxes (in XLR lengths), each shortest first. A stereo
## DI box (Patch.width 2) has two of its XLR and two of its instrument cables.
static func _cable_labels(doc: Dictionary, world: Dictionary) -> PackedStringArray:
	var display: String = doc.get("units", "in")
	var cables: Array = []  # [kind's place, length, label]
	for run in MicCables.runs(doc, world):
		for i in Patch.width(KitDoc.find_item(doc, run["from"])):
			cables.append([0 if run["kind"] == "xlr" else 1, run["standard"], MicCables.label(run, display)])
	for link in Cables.links(doc, world["xforms"]):
		for id in [link["from"], link["to"]]:
			var di := KitDoc.find_item(doc, id)
			if di["type"] != "di_box":
				continue
			var length := MicCables.standard(link["length"], "xlr", display)
			for i in Patch.width(di):
				cables.append([2, length, "Instrument cable, %s" % MicCables.length_label(length, display)])
			break
	cables.sort()
	return PackedStringArray(cables.map(func(c: Array) -> String: return c[2]))


## `inputs` (InputList.rows), when given, follows the parts as "Input list".
static func to_csv(list: Array, inputs: Array = []) -> String:
	var s := "Category,Item,Qty\n"
	for r in list:
		s += "%s,%s,%d\n" % [_csv_field(str(r["category"])), _csv_field(str(r["label"])), int(r["qty"])]
	if not inputs.is_empty():
		s += "\nInput list\n%s\n" % ",".join(_INPUT_HEADERS)
		for r in inputs:
			s += ",".join(_input_fields(r).map(_csv_field)) + "\n"
	return s


static func to_text(list: Array, kit_name: String, inputs: Array = []) -> String:
	var s := "%s — parts list\n" % kit_name
	var cat := ""
	for r in list:
		if r["category"] != cat:
			cat = r["category"]
			s += "\n%s\n" % cat
		s += "  %d × %s\n" % [int(r["qty"]), r["label"]]
	if not inputs.is_empty():
		s += "\nInput list\n  %s\n" % " · ".join(_INPUT_HEADERS)
		for r in inputs:
			s += "  %s\n" % " · ".join(_input_fields(r))
	return s


static func _input_fields(row: Dictionary) -> Array:
	return [row["input"], row["picks_up"], row["mic"], row["held_by"], row["cable"]]


static func _csv_field(v: String) -> String:
	if v.contains(",") or v.contains("\"") or v.contains("\n"):
		return "\"%s\"" % v.replace("\"", "\"\"")
	return v
