extends TestCase


func test_length_conversions() -> void:
	assert_near(Units.to_m(14.0, "in"), 0.3556)
	assert_near(Units.to_m(56.0, "cm"), 0.56)
	assert_near(Units.from_m(0.3556, "in"), 14.0)


func test_format_length() -> void:
	assert_eq(Units.format_length(0.5, "in"), "19.7 in")
	assert_eq(Units.format_length(1.82, "in"), "5 ft 11.7 in")
	assert_eq(Units.format_length(0.356, "cm"), "35.6 cm")
	assert_eq(Units.format_length(1.82, "cm"), "182 cm")


func test_format_length_rounds_before_splitting_feet() -> void:
	assert_eq(Units.format_length(Units.to_m(71.97, "in"), "in"), "6 ft 0 in")


## Room distances are estimates: to 0.1 m, or to the whole inch.
func test_format_distance() -> void:
	assert_eq(Units.format_distance(16.48, "cm"), "16.5 m")
	assert_eq(Units.format_distance(1.2, "cm"), "1.2 m")
	assert_eq(Units.format_distance(3.0, "cm"), "3 m")
	assert_eq(Units.format_distance(16.48, "in"), "54 ft 1 in")
	assert_eq(Units.format_distance(Units.to_m(56.9, "in"), "in"), "4 ft 9 in")
	assert_eq(Units.format_distance(0.5, "in"), "20 in")
	assert_eq(Units.format_distance(Units.to_m(71.6, "in"), "in"), "6 ft 0 in")


func test_format_param() -> void:
	assert_eq(Units.format_param(14.0, "in", "in"), "14 in")
	assert_eq(Units.format_param(14.0, "in", "cm"), "35.6 cm")
	assert_eq(Units.format_param(56.0, "cm", "in"), "22 in")
	assert_eq(Units.format_param(20.0, "deg", "cm"), "20°")
	assert_eq(Units.format_param(4.0, "count", "in"), "4")


func test_size_label() -> void:
	assert_eq(Units.size_label(10, 8, "in"), "10 × 8 in")
	assert_eq(Units.size_label(14, 5.5, "cm"), "35.6 × 14 cm")


func test_format_short() -> void:
	assert_eq(Units.format_short(0.18, "cm"), "18 cm")
	assert_eq(Units.format_short(0.178, "in"), "7 in")
	assert_eq(Units.format_short(0.36, "in"), "1 ft 2 in")
	assert_eq(Units.format_short(Units.to_m(12.0, "in"), "in"), "1 ft 0 in")
	assert_eq(Units.format_short(Units.to_m(11.4, "in"), "in"), "11 in")
