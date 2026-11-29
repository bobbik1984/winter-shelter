class_name CampPairLayout
extends Resource

## [GAME] Authored in the map frame (+X downwind). Both camps use the real terrain,
## wind and snow queries; the location names are never shown as unprobed readings.
@export var center := Vector2(12.0, -6.0)
@export var near_offset := Vector2(-5.0, 0.0)
@export var far_offset := Vector2(5.0, 0.0)
@export var wood_offset := Vector2(-7.5, -1.5)
@export var bedding_offset := Vector2(-7.0, 2.0)
@export var forest_offset := Vector2(-11.0, -1.0)
## [TUNE] View starts a few metres back from the gap, along the camera's ground axis.
@export var start_offset := Vector2(-2.4, 1.0)
@export var start_setback_m := 2.6
@export var clearing_m := 3.5
@export var drift_supply_clearance_m := 9.0
## [TUNE] Two low banks and a saddle connect to the existing valley at the margin.
@export var bench_elevation_m := 2.2
@export var bank_height_m := 2.1
@export var bank_width_m := 4.3
@export var bank_length_m := 6.0
@export var forest_bank_x_m := -10.5
@export var saddle_z_m := 4.5
@export var saddle_width_m := 2.3
@export var saddle_drop := 0.7
@export var inner_radius_m := 12.0
@export var outer_radius_m := 18.0
@export var near_snow_m := 0.95
@export var far_snow_m := 2.45

func _weight(offset: Vector2) -> float:
	return 1.0 - smoothstep(inner_radius_m, outer_radius_m, offset.length())

func surface(map_pos: Vector2, valley: float) -> float:
	var p := map_pos - center
	var weight := _weight(p)
	if weight <= 0.0:
		return valley
	var length_factor := exp(-pow(p.y / bank_length_m, 2))
	var forest_bank := exp(-pow((p.x - forest_bank_x_m) / bank_width_m, 2))
	var saddle := 1.0 - saddle_drop * exp(-pow((p.y - saddle_z_m) / saddle_width_m, 2))
	var ridge := exp(-pow(p.x / bank_width_m, 2)) * saddle
	return lerpf(valley, bench_elevation_m + bank_height_m * (forest_bank + ridge) * length_factor, weight)

func snow(map_pos: Vector2, valley_depth: float) -> float:
	var p := map_pos - center
	var depth := lerpf(near_snow_m, far_snow_m, smoothstep(near_offset.x, far_offset.x, p.x))
	return lerpf(valley_depth, depth, _weight(p))
