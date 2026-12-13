extends Resource
## [TUNE] Fixed episode. Minutes are game time, warmth is an abstract reserve.
@export var map_seed := 686950
## [TUNE] Field camera. Keep inspection and bed cameras independent.
@export var field_yaw_deg := 45.0
@export var field_pitch_deg := 33.0
@export var field_distance := 23.5
@export var camps := [Vector2(-5, 0), Vector2(6, -3)]
@export var spawn := Vector2(0, 4)
@export var boundary := Vector2(13, 9)
@export var range_m := 2.15
@export var camp_reach := [2.3, 3.25]
@export var clearance := [1.5, 2.58]
@export var fire_distance := [2.55, 3.65]
@export var ignition_minutes := 5
@export var clear_minutes := 8
@export var wake_interval := 180
@export var gain_decay := 0.6
@export var night_speed := 78.0
@export var clear_sky_after := 65.0
@export var solar_latitude := 46.0
@export var solar_declination := -21.0
@export var noon := 730.0
@export var pace := 3.3
@export var travel_minutes := 0.98
@export var start := 730
@export var sunset := 990
@export var deadline := 1100
@export var dawn := 1860
@export var wind_from := Vector2.LEFT
@export var high_min_depth := 2.0
@export var high_min_slope := 8.0
@export var survey_minutes := 2
@export var harvest_minutes := 6
@export var capacity := 7
@export var bundles := Vector3i(2,2,1)
@export var base_depth := 0.68
@export var drift_depth := 1.78
@export var drift_extent_squared := 14.0
@export var depth_variation := 0.12
@export var work := [[10, 12, 12, 12, 9], [26, 28, 23, 16, 12]]
## [GAME] Each vector is fuel, bedding, bark. Costs are committed per stage.
@export var costs := [
	[Vector3i.ZERO, Vector3i(1,0,0), Vector3i(0,1,0), Vector3i(1,0,0), Vector3i.ZERO],
	[Vector3i.ZERO, Vector3i.ZERO, Vector3i(0,1,0), Vector3i(1,0,0), Vector3i.ZERO]]
@export var dusk_factor := 1.5
@export var fire_cost := Vector3i(2,0,1)
@export var fire_minutes := 300
@export var extra_log := 150
@export var dry_minutes := 25
@export var bed_minutes := 14
@export var build_wet := [0.22, 0.48]
@export var loss := [3.15, 1.50]
@export var ground_loss := 2.25
@export var wind_loss := 2.8
@export var wet_loss := 3.2
@export var fire_gain := 4.0
@export var wake_at := 52.0
@export var critical := 26.0
@export var exercise_gain := 13.0
@export var exercise_minutes := 12
@export var snow_event := 1570
@export var vent_penalty := 2.8
@export var resources := [
	[Vector2(-7,3),0,8], [Vector2(-3.5,3),1,5], [Vector2(-9,-2),2,3],
	[Vector2(1.6,1.2),2,3], [Vector2(3.5,3.8),1,5], [Vector2(9,1),0,6],
	[Vector2(-3,-4),0,6], [Vector2(10,-5.4),1,5], [Vector2(3,-6),2,2]]

## [TUNE] Body reserve, outdoor rates per hour, fire and recovery.
@export var daytime_loss := 6.0
@export var nighttime_loss := 11.0
@export var movement_heat := 2.5
@export var effort_heat := 3.5
@export var fire_reach := 1.95
@export var fire_offset := 0.48
@export var fireside_gain := 24.0
@export var bask_gain := 64.0
@export var bask_minutes := 15
@export var stamina_cost := 0.17
@export var activity_cost := 16.0
@export var sleep_recovery := 0.22
@export var rest_recovery := 0.5
@export var tired_at := 28.0
@export var fatigue_delay := 1.15
@export var cool_at := 70.0
@export var comfortable_at := 85.0
@export var ember_minutes := 60
@export var low_fire_minutes := 40
@export var blaze_minutes := 65
@export var blaze_power := 1.6
@export var ember_power := 0.18
@export var low_power := 0.5
## [GAME] Simulated bed air index in game degrees, not a measured temperature.
@export var bed_base_c := [-7.0,-2.5]
@export var heat_transfer := [1.0,0.38]
@export var wind_leak := 0.38
@export var warm_time := 18.0
@export var cooling_time := 36.0
@export var heat_per_degree := 0.64
@export var wind_chill := 3.0
@export var baffle_minutes := 18
@export var baffle_factor := 0.32
@export var baffle_cost := Vector3i(1,1,0)
@export var rescue_minutes := 40
@export var wake_recovery := 5.0
@export var night_start_speed := 18.0
@export var slow_seconds := 1.6
