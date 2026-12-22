class_name AcousticMaterials
## Sound absorption of room surfaces, people, panels, bass traps and air, in
## six octave bands. A coefficient is the share of the sound a surface does not
## send back.

const BANDS := [125, 250, 500, 1000, 2000, 4000]
## A mean coefficient is capped here, so ln(1 - alpha) stays finite.
const MAX_ALPHA := 0.99

## Source: Everest & Pohlmann, Master Handbook of Acoustics, absorption table.
## "on" lists the surfaces a material can cover.
const MATERIALS := {
	"painted_concrete": {"name": "Painted concrete or block", "on": ["wall", "ceiling"],
			"alpha": [0.10, 0.05, 0.06, 0.07, 0.09, 0.08]},
	"brick": {"name": "Bare brick", "on": ["wall", "ceiling"],
			"alpha": [0.03, 0.03, 0.03, 0.04, 0.05, 0.07]},
	"plaster": {"name": "Plaster on masonry", "on": ["wall", "ceiling"],
			"alpha": [0.013, 0.015, 0.02, 0.03, 0.04, 0.05]},
	"plasterboard": {"name": "Plasterboard on studs", "on": ["wall", "ceiling"],
			"alpha": [0.29, 0.10, 0.05, 0.04, 0.07, 0.09]},
	"wood_panel": {"name": "Wood panelling", "on": ["wall", "ceiling"],
			"alpha": [0.28, 0.22, 0.17, 0.09, 0.10, 0.11]},
	"glass": {"name": "Glass", "on": ["wall", "ceiling"],
			"alpha": [0.18, 0.06, 0.04, 0.03, 0.02, 0.02]},
	"curtains": {"name": "Heavy curtains", "on": ["wall", "ceiling"],
			"alpha": [0.14, 0.35, 0.55, 0.72, 0.70, 0.65]},
	"acoustic_tiles": {"name": "Suspended acoustic tiles", "on": ["ceiling"],
			"alpha": [0.76, 0.93, 0.83, 0.99, 0.99, 0.94]},
	"concrete": {"name": "Concrete", "on": ["floor"],
			"alpha": [0.01, 0.01, 0.015, 0.02, 0.02, 0.02]},
	"wood_floor": {"name": "Wooden floor", "on": ["floor"],
			"alpha": [0.15, 0.11, 0.10, 0.07, 0.06, 0.07]},
	"tiles": {"name": "Tiles", "on": ["floor"],
			"alpha": [0.02, 0.03, 0.03, 0.03, 0.03, 0.02]},
	"carpet": {"name": "Carpet", "on": ["floor"],
			"alpha": [0.02, 0.06, 0.14, 0.37, 0.60, 0.65]},
}

## Wall and ceiling panels by thickness in cm. Source: published Owens Corning
## 703 board data, A-mounting. Values above 1 are the panel's edge effect.
const PANEL := {
	"5": [0.17, 0.86, 1.14, 1.07, 1.02, 0.98],
	"10": [0.84, 1.24, 1.24, 1.08, 1.00, 0.97],
}

## Bass trap, per m² of its front face. An estimate: no published corner-trap
## measurement was to hand.
const TRAP := [0.60, 0.85, 0.99, 0.99, 0.99, 0.99]

## m² of absorption per person. Source: Everest & Pohlmann, Master Handbook of
## Acoustics (2.5 to 5.0 sabins per person).
const PERSON := [0.23, 0.33, 0.39, 0.43, 0.46, 0.46]

# The air the ISO 9613-1 formula is worked for.
const _AIR_KELVIN := 293.15
const _AIR_HUMIDITY := 50.0
# Pressure over the reference 101.325 kPa.
const _AIR_PRESSURE := 1.0


## The six values of a material, or empty for an unknown id.
static func alpha(id: String) -> PackedFloat64Array:
	if not MATERIALS.has(id):
		return PackedFloat64Array()
	return PackedFloat64Array(MATERIALS[id]["alpha"])


## The mean of the 500 and 1000 Hz values of a known material.
static func mid(id: String) -> float:
	var a := alpha(id)
	return (a[2] + a[3]) * 0.5


## [[id, name], ...] of the materials for "wall", "ceiling" or "floor".
static func options(kind: String) -> Array:
	var out := []
	for id in MATERIALS:
		if MATERIALS[id]["on"].has(kind):
			out.append([id, MATERIALS[id]["name"]])
	return out


## Energy attenuation of air per metre in a band, from ISO 9613-1 at 20 °C,
## 50 % humidity and 101.325 kPa. Counted in the high bands only.
static func air_m(band: int) -> float:
	if band < 4:
		return 0.0
	var f: float = BANDS[band]
	# Temperature over the reference 20 °C.
	var t := _AIR_KELVIN / 293.15
	# Molar concentration of water vapour, %.
	var saturation := pow(10.0, -6.8346 * pow(273.16 / _AIR_KELVIN, 1.261) + 4.6151)
	var h := _AIR_HUMIDITY * saturation / _AIR_PRESSURE
	# Relaxation frequencies of oxygen and nitrogen, Hz.
	var fr_o := _AIR_PRESSURE * (24.0 + 4.04e4 * h * (0.02 + h) / (0.391 + h))
	var fr_n := _AIR_PRESSURE / sqrt(t) * (9.0 + 280.0 * h * exp(-4.170 * (pow(t, -1.0 / 3.0) - 1.0)))
	var db_per_m := 8.686 * f * f * (1.84e-11 / _AIR_PRESSURE * sqrt(t)
			+ pow(t, -2.5) * (0.01275 * exp(-2239.1 / _AIR_KELVIN) / (fr_o + f * f / fr_o)
			+ 0.1068 * exp(-3352.0 / _AIR_KELVIN) / (fr_n + f * f / fr_n)))
	# dB/m to energy per metre: 10 log10(e) dB is a factor of e.
	return db_per_m / (10.0 / log(10.0))
