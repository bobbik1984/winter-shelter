extends Resource
## [TUNE] Reference episode. Minutes are game time, warmth is an abstract reserve.
@export var map_seed := 686950
## [TUNE] Field and placement share one view. The bed camera is independent.
@export var field_yaw_deg := 45.0
@export var field_pitch_deg := 30.0
@export var field_distance := 25.8
## [TUNE] One vertical screen of touch travel spans the zoom range.
@export var field_zoom := Vector2(10,33)
## [TUNE] Visual bend at the crown, terrain attenuation and gust response.
@export var tree_flex := 0.115
@export var tree_lee := 0.83
@export var tree_frequency := 0.73
@export var tree_response := 2.6
@export var tree_spring := 6.0
@export var tree_damping := 0.72
@export var tree_gust_weight := 0.88
@export var tree_lag := 0.58
## [TUNE] Outer spruce detail enters and leaves at different radii.
@export var tree_detail_range := Vector2(10.0,12.0)
## [TUNE] Keep the same foreground trees culled throughout placement.
@export var tree_fade_range := 11.5
@export var tree_fade_width := 2.5
@export var preview_tree_width := 4.0
## [TUNE] Preview only. Reference figure stands clear of the rotating footprint.
@export var preview_margin := 0.68
@export var preview_stand := [Vector2(1.85,1.65),Vector2(2.45,2.35),Vector2(2.3,2.1),Vector2(2.3,2.4)]
## [TUNE] Nearby firewood, bedding and birch indices for the guided clearing.
@export var lesson_supplies := [0,1,3]
@export var camps := [Vector2(-5, 0), Vector2(6, -3)]
## [TUNE] Raised wind lip behind the deep site. Offset, width, depth and height (m).
@export var snow_lip := Vector4(3.55,4.55,1.48,1.26)
@export var spawn := Vector2(0, 4)
## [TUNE] The standard clearing is reserved for practice. Seeded forests move
## entire resource groups with their outcrops, leaving the final approach clear.
@export var clearing_shift := Vector2(1.65,1.35)
@export var grove_drift := Vector2(5.0,4.0)
@export var outer_stretch := Vector2(1.12,1.36)
@export var bank_radius := Vector2(5.8,7.4)
@export var wild_ridge := Vector3(1.34,0.10,0.16)
@export var far_banks := [Vector2(-83,22),Vector2(79,-24),Vector2(48,53),Vector2(3,-55),
	Vector2(-65,-48),Vector2(-23,50),Vector2(-119,-18),Vector2(120,17),Vector2(58,-81),Vector2(-72,81)]
@export var bank_stock := Vector3i(5,3,2)
@export var bank_clearance := 12.0
@export var bank_timber_radius := Vector2(6.4,9.5)
@export var shadow_range := 19.0
@export var bank_stand_count := 7
@export var flare_range := 5.4
## [TUNE] Overnight camera distances in metres and elevation angles in degrees.
@export var bed_distances := Vector4(7.1,9.2,8.4,8.2)
@export var night_distance := Vector4(12.6,14.5,12.3,13.3)
@export var camp_pitch := Vector2(16,24)
@export var orbit_rate := 0.043
@export var orbit_limit := 0.44
@export var night_fog := 0.017
## [TUNE] Playable half extents. Deeper valley is a separate, optional run.
@export var valley_sizes := [Vector2(104,72), Vector2(136,94)]
@export var outer_minutes := 0.34
@export var outer_pace := 5.6
@export var highlands := Vector3(32,4.2,0.069)
## [TUNE] Infill between the playable clearing and the clustered outer forest.
@export var fringe_half_extent := Vector2(36,29)
@export var fringe_attempts := 200
@export var glade_extent := Vector2(11.5,10)
@export var wood_lots := 298
@export var wood_spread := 8.0
@export var forest_range := 53.0
@export var inner_sizes := [Vector2(20,14), Vector2(26,18)]
@export var pass_spawn := Vector2(0,14)
@export var sparse_stock := {0:2,1:1,2:0,3:0,4:1,5:0,6:0,7:1,8:0,9:0,10:0}
@export var rich_yields := {11:4,13:3,14:2,15:4,16:2,17:5,18:5,19:5,22:5,25:5,28:5,31:5,34:5}
@export var groves := {11:"西岭倒木",13:"东滩草甸",15:"北坳桦林",17:"风折林",18:"南坡草甸",19:"西岬",22:"白桦鞍部",25:"东崖",28:"草海",31:"双石岭",34:"月牙坳"}
@export var discovery_radius := 3.2
@export var route_cell := 0.5
@export var crag_clearance := 1.5
@export var tree_clearance := 0.49
@export var return_hint := 6.0
@export var boundary_warning := 0.6
@export var relief_start := 10.0
@export var relief_end := 22.0
@export var ridge_profile := Vector3(1.3,1.2,1.1)
@export var ridge_frequency := Vector3(0.36,0.58,0.15)
@export var camera_follow_start := 7.0
@export var camera_follow_full := 17.0
@export var range_m := 2.15
@export var camp_reach := [2.3, 3.25, 2.6, 2.6]
@export var clearance := [1.5, 2.58, 1.86, 1.86]
@export var fire_distance := [2.55, 3.65, 2.66, 2.75]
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
@export var nightfall := 1100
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
@export var work := [[10, 12, 12, 12, 9], [26, 28, 23, 16, 12], [12,9,10,8,6], [5,8,9,6,7]]
## [GAME] Each vector is fuel, bedding, bark. Costs are committed per stage.
@export var costs := [
	[Vector3i.ZERO, Vector3i(1,0,0), Vector3i(0,1,0), Vector3i(1,0,0), Vector3i.ZERO],
	[Vector3i.ZERO, Vector3i.ZERO, Vector3i(0,1,0), Vector3i(1,0,0), Vector3i.ZERO],
	[Vector3i(1,0,0),Vector3i(1,0,0),Vector3i(0,1,0),Vector3i.ZERO,Vector3i.ZERO],
	[Vector3i.ZERO,Vector3i(1,0,0),Vector3i(0,1,0),Vector3i.ZERO,Vector3i.ZERO]]
@export var dusk_factor := 1.5
@export var fire_cost := Vector3i(2,0,1)
@export var fire_minutes := 300
@export var extra_log := 150
@export var dry_minutes := 25
@export var bed_minutes := 14
@export var build_wet := [0.22, 0.48, 0.12, 0.10]
@export var loss := [1.63, 0.94, 3.21, 3.00]
@export var ground_loss := 2.25
@export var wind_loss := 2.8
@export var wet_loss := 3.2
@export var fire_gain := 4.0
@export var wake_at := 52.0
@export var critical := 26.0
@export var exercise_gain := 13.0
@export var exercise_minutes := 12
@export var snow_event := 1570
@export var resources := [
	[Vector2(-7,3),0,8], [Vector2(-3.5,3),1,5], [Vector2(-9,-2),2,3],
	[Vector2(1.6,1.2),2,3], [Vector2(3.5,3.8),1,5], [Vector2(9,1),0,6],
	[Vector2(-3,-4),0,2], [Vector2(10,-5.4),1,5], [Vector2(3,-6),2,2],
	[Vector2(-8,-0.22),0,6], [Vector2(-1.3,5.9),0,2],
	[Vector2(-16,1),0,8], [Vector2(-16,-1.8),2,3],
	[Vector2(16,2),1,6], [Vector2(16,-0.8),2,4],
	[Vector2(0,-11),0,8], [Vector2(2.8,-11),2,4],
	[Vector2(-117,-70),0,12], [Vector2(114,73),1,9],
	[Vector2(-67,-6),0,12], [Vector2(-65,-8),2,4], [Vector2(-70,-6),1,6],
	[Vector2(-28,-43),0,12], [Vector2(-26,-45),2,4], [Vector2(-31,-43),1,6],
	[Vector2(64,5),0,12], [Vector2(66,3),2,4], [Vector2(61,5),1,6],
	[Vector2(14,43),1,10], [Vector2(16,41),2,4], [Vector2(11,43),0,8],
	[Vector2(42,-33),0,12], [Vector2(44,-35),2,4], [Vector2(39,-33),1,6],
	[Vector2(-45,34),1,10], [Vector2(-43,32),2,4], [Vector2(-48,34),0,8],
	[Vector2(-115,-72),2,4], [Vector2(-120,-70),1,6],
	[Vector2(116,71),2,4], [Vector2(111,73),0,8]]

## [TUNE] Body reserve, outdoor rates per hour, fire and recovery.
@export var daytime_loss := 4.4
@export var nighttime_loss := 9.4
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
## [TUNE] Air, exposure and direct radiation. Rates are game reserve points/hour.
@export var bed_base_c := [-7.0,-2.5,-9.0,-8.5]
@export var weather_degrees := 1.6
@export var cold_layer_c := 1.35
@export var layer_depth := 0.33
@export var bench_rise := 0.18
@export var bench_minutes := 16
@export var bed_sill := [0.055,0.41,0.0,0.0]
@export var bed_draft := [1.10,0.32,1.0,0.92]
@export var raised_draft_cut := 0.54
@export var ground_min := 0.32
@export var pad_resistance := 10.0
@export var mat_settle_hours := 5.0
@export var compression := 0.16
@export var contact_wet := 0.32
@export var heat_transfer := [1.12,0.0,1.42,1.32]
@export var radiant_range := 2.85
@export var radiant_height := 0.52
@export var body_height := 0.29
@export var opening_half := [0.56,0.0,1.28,0.87]
@export var opening_height := [1.19,0.0,1.65,1.34]
@export var screen_view := 0.60
@export var reflector_half_width := 0.92
@export var reflector_courses := 5
@export var log_pitch := 0.159
@export var night_frost := 0.18
@export var breath_cycle := 3.9
@export var shiver_rate := 37.0
@export var shiver_size := 0.012
@export var baffle_minutes := 18
@export var baffle_factor := 0.32
@export var baffle_cost := Vector3i(1,1,0)
@export var rescue_minutes := 40
@export var wake_recovery := 5.0
@export var night_start_speed := 18.0
@export var slow_seconds := 1.6

@export var forest := [Vector2(-9,0.8),Vector2(-8,-4.7),Vector2(-6.2,-4.3),Vector2(-4.9,-6.2),Vector2(-10,5),Vector2(11,-2),Vector2(10.7,3),Vector2(1,-6),Vector2(0,-6.3),Vector2(-1.2,-7),Vector2(3.9,-7.8),Vector2(9.1,-7.2),Vector2(-10.8,-2.0),
	Vector2(-18,0),Vector2(-17,3),Vector2(-18,-3),Vector2(14,4),
	Vector2(18,1),Vector2(-2,-12),Vector2(3,-13),Vector2(-24,-12),
	Vector2(15,16),Vector2(10,10),Vector2(-10,11),Vector2(-4,12)]

@export var rocks := [Vector2(0.55,-3.85),Vector2(8.8,-7.1),Vector2(-10,4.8),Vector2(10,4),Vector2(-6,-5),Vector2(-13,-6),Vector2(13,-1),Vector2(-17,6),Vector2(14,-8),Vector2(6,-13),
	Vector2(-22,-13),Vector2(-13,14),Vector2(20,13),
	Vector2(-71,-8),Vector2(-72,-5),Vector2(60,3),Vector2(59,6),Vector2(60,9),
	Vector2(38,-35),Vector2(45,-31),Vector2(-32,-45),Vector2(-49,32),
	Vector2(10,41),Vector2(-121,-72),Vector2(110,71),Vector2(-42,12),Vector2(37,20)]

## [GAME] Stocked wood comes from deadwood only. A snag loses its wind shadow on felling.
## [GAME] Clear fall lines for each snag in this valley.
@export var snags := {5:Vector2(-1,0.23),9:Vector2(-0.24,-1)}
@export var twigs := [6,10]
@export var split_minutes := 3
@export var fell_minutes := 12
@export var pick_minutes := 2
@export var fell_seconds := 1.28
@export var chop_seconds := 0.96
## [TUNE] Game minutes per screen second while building, normal and fast.
@export var work_speed := Vector2(7.0,14.0)
@export var gather_seconds := 0.64
## [TUNE] Wind shadow length, half width and strength. Not real weather measurements.
@export var fir_shadow := Vector3(8,2.2,0.57)
@export var rock_shadow := Vector3(8,2.35,0.73)
@export var snag_shadow := Vector3(6,1.25,0.38)
@export var birch_shadow := Vector3(4,0.9,0.19)
@export var slope_samples := 6
@export var slope_stride := 0.9
@export var slope_shelter := 0.64
@export var min_wind := 0.16
@export var field_chill := 5.2
@export var fuel_wind_cost := 0.23
@export var heat_wind_cost := 0.18
@export var watch_minutes := 90
@export var watch_cost := 0.11
@export var watch_gain := 16.0
@export var late_warning := 35
@export var pickup_distance := 0.88
@export var wall_shelter := 0.62
@export var wall_stage := 2
@export var step_sound_distance := 0.92

## [TUNE] Site survey, usable half widths/lengths, support and floor limits in map metres.
@export var layout_radius := 4.0
@export var probe_reach := 0.18
@export var footprint := [Vector2(.79,1.39),Vector2(1.42,1.48),Vector2(1.54,1.03),Vector2(1.13,1.63)]
@export var support_reach := 3.4
@export var root_shadow := Vector3(5.5,1.75,0.62)
@export var log_snap := 1.65
@export var log_sites := [Vector2(-12,1),Vector2(4,8),Vector2(13.805,-10.718),Vector2(-20.182,8.791),Vector2(-62,-9),Vector2(24.269,39.591)]
@export var log_faces := [1,1,3,0,1,2]
@export var door_margin := 0.31
@export var fire_margin := 0.36
@export var pitch_limit := 28.0
@export var cave_limit := 42.0
@export var trench_min := 0.3
@export var cave_edge := 1.30
@export var floor_margin := 0.08
@export var trench_max := 1.12
@export var pit_max := 1.62
@export var dry_wall := 1.0
@export var dig_extra := 18.0
@export var wet_per_m := 0.16
@export var wind_floor_gain := 0.48
@export var wall_logs := 1
@export var wall_minutes := 14
@export var wall_gap := 0.83
@export var reflected := 0.53
@export var wall_wind_factor := 0.77
## [TUNE] Weather events in game minutes. Rise, crest, fade, additional wind.
@export var fronts := [Vector4(832,853,885,0.55),Vector4(971,1010,1075,0.86),Vector4(1230,1290,1370,1.07),Vector4(1495,1570,1690,1.42)]
@export var rapid_loss := 12.0
@export var gale := 1.25
@export var alert_span := 25
@export var gust_chill := 1.85
@export var night_chill := 1.8
@export var lee_clear := 0.74

## [TUNE] Drifts near distant supply areas. XY centre, radius, additional snow metres.
@export var drifts := [Vector4(-21,-7,6.5,2.24),Vector4(20,6,6.0,2.35),Vector4(2,-17,6.0,2.5),Vector4(-60,-16,6.5,2.32),Vector4(57,12,6.3,2.4)]

## [GAME] 1.0 Weather templates: 0=Blizzard/Snowfall (baseline), 1=Clear Frigid (-26C), 2=Shifting Wind.
## [TUNE] Extra hourly cold loss, wind multiplier, snowfall vent-clog flag (1/0), shift minute (-1 = none).
@export var weather_names := ["暴风降雪夜", "晴冷静夜", "半夜转向风"]
@export var weather_notes := ["强阵风 · 夜间降雪易堵通风口", "极寒 -26°C · 微风无降雪，重隔热", "02:00 风向偏转 90° · 留双风向余量"]
@export var weather_cold := [0.0, 1.45, 0.35]
@export var weather_wind := [1.0, 0.42, 0.92]
@export var weather_clog := [true, false, true]
@export var wind_shift_minute := 1560
## [TUNE] Day-2 storm reinforcement escalation (preserves built camp, pile and felled trees).
@export var day2_cold_bonus := 0.75
@export var day2_wind_boost := 1.22
@export var day2_min_warmth := 68.0
@export var day2_min_stamina := 65.0

@export_group("Snow history")
## [TUNE] Visual only. Metres, simulated minutes and compacted-snow fractions.
@export var print_pitch := 0.105
@export var print_stride := 0.46
@export var print_load_gain := 0.42
@export var pack_radius := 0.39
@export var pack_gain := 0.26
@export var pit_radius := 1.12
@export var thaw_minutes := 95.0
@export var thaw_interval := 12
@export var flurry_per_hour := 0.004
@export var storm_per_hour := 0.018
@export var night_drift_rate := 0.005
@export var cover_fade := Vector3(2.2,8.4,3.2)
@export var snow_sink := Vector2(0.035,0.085)
@export var cave_entry_fraction := 0.55
@export var spoil_rise := 0.29
