class_name PartsList
## A shopping list of the kit: one row per distinct piece, grouped by catalog
## category, with labels in the kit's display units.

const CATEGORY_NAMES := {
	"drums": "Drums", "cymbals": "Cymbals", "hardware": "Hardware",
	"percussion": "Percussion", "electronic": "Electronics", "sound": "Sound", "room": "Room",
}


## Rows `{category, label, qty}`: categories in catalog order, pieces in the
## order they were added, identical labels merged.
static func rows(doc: Dictionary) -> Array[Dictionary]:
	var display: String = doc.get("units", "in")
	var by_cat := {}
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		var cat := t.category if t != null else "hardware"
		var label := t.parts_label(it["params"], display) if t != null else str(it["type"])
		if not by_cat.has(cat):
			by_cat[cat] = {"order": [], "qty": {}}
		var group: Dictionary = by_cat[cat]
		if not group["qty"].has(label):
			group["order"].append(label)
			group["qty"][label] = 0
		group["qty"][label] += 1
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


static func to_csv(list: Array) -> String:
	var s := "Category,Item,Qty\n"
	for r in list:
		s += "%s,%s,%d\n" % [_csv_field(str(r["category"])), _csv_field(str(r["label"])), int(r["qty"])]
	return s


static func to_text(list: Array, kit_name: String) -> String:
	var s := "%s — parts list\n" % kit_name
	var cat := ""
	for r in list:
		if r["category"] != cat:
			cat = r["category"]
			s += "\n%s\n" % cat
		s += "  %d × %s\n" % [int(r["qty"]), r["label"]]
	return s


static func _csv_field(v: String) -> String:
	if v.contains(",") or v.contains("\"") or v.contains("\n"):
		return "\"%s\"" % v.replace("\"", "\"\"")
	return v
