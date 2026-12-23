class_name Units
## Unit conversion and display formatting. Scene lengths are metres.

const IN := "in"
const CM := "cm"
const _METRES_PER := {"in": 0.0254, "cm": 0.01, "m": 1.0, "ft": 0.3048}


static func to_m(value: float, unit: String) -> float:
	return value * _METRES_PER[unit]


static func from_m(metres: float, unit: String) -> float:
	return metres / _METRES_PER[unit]


## Rounds to `decimals` places and drops trailing zeros ("14", "35.6").
static func trim(value: float, decimals: int = 1) -> String:
	var s := String.num(snappedf(value, pow(10.0, -decimals)), decimals)
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return "0" if s == "-0" else s


## A scene length for display: "19.7 in", "5 ft 11.7 in", "35.6 cm", "182 cm".
static func format_length(metres: float, display: String) -> String:
	if display == CM:
		var cm := from_m(metres, CM)
		return "%s cm" % (trim(cm, 0) if absf(cm) >= 100.0 else trim(cm))
	var inches := snappedf(from_m(metres, IN), 0.1)
	if absf(inches) >= 24.0:
		var feet := floori(absf(inches) / 12.0)
		var rest := absf(inches) - feet * 12.0
		return "%s%d ft %s in" % ["-" if inches < 0 else "", feet, trim(rest)]
	return "%s in" % trim(inches)


## A room distance, as precisely as an estimate is: to 0.1 m in a
## centimetre kit ("16.5 m"), to the whole inch in an inch kit ("54 ft 1 in",
## "20 in").
static func format_distance(metres: float, display: String) -> String:
	if display == CM:
		return "%s m" % trim(metres)
	var inches := roundi(from_m(metres, IN))
	if absi(inches) >= 24:
		return "%s%d ft %d in" % ["-" if inches < 0 else "", floori(absi(inches) / 12.0), absi(inches) % 12]
	return "%d in" % inches


## A tip's distance: whole centimetres ("18 cm"), or whole inches, as feet
## and inches from 12 in up ("7 in", "1 ft 2 in").
static func format_short(metres: float, display: String) -> String:
	if display == CM:
		return "%d cm" % roundi(from_m(metres, CM))
	var inches := roundi(from_m(metres, IN))
	if absi(inches) >= 12:
		return "%s%d ft %d in" % ["-" if inches < 0 else "", floori(absi(inches) / 12.0), absi(inches) % 12]
	return "%d in" % inches


## A parameter value for display in the chosen units ("14 in", "35.6 cm", "20°", "4").
static func format_param(value: float, unit: String, display: String) -> String:
	match unit:
		IN, CM:
			return "%s %s" % [trim(from_m(to_m(value, unit), display)), display]
		"deg":
			return "%s°" % trim(value)
		"count":
			return trim(value, 0)
		_:
			return trim(value, 2)


## A drum size label: "10 × 8 in", "35.6 × 14 cm".
static func size_label(diameter_in: float, depth_in: float, display: String) -> String:
	var a := from_m(to_m(diameter_in, IN), display)
	var b := from_m(to_m(depth_in, IN), display)
	return "%s × %s %s" % [trim(a), trim(b), display]
