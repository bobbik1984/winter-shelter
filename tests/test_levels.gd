extends RefCounted

## L1（D12）：关卡数据与抽取。种子可复现、抽取落在本关范围、自由模式 = 现有默认值、命令行解析、解锁规则。

const VALID_PRESETS := ["RaisedCave", "BasicCave", "SnowTrench", "LeanTo", "TreeWell", "Quinzhee", "RockOverhang", "FallenLog"]
const WEATHERS := ["clear", "overcast", "storm"]
const SAMPLE_SEEDS := 300

var _passed := 0
var _failures: Array[String] = []

func _check(ok: bool, msg: String) -> void:
	if ok:
		_passed += 1
	else:
		_failures.append(msg)

func run() -> Dictionary:
	_passed = 0
	_failures = []
	var tuning := load("res://resources/tuning.tres") as Tuning
	var defs: Array[LevelDef] = []
	for i in range(LevelState.LEVEL_COUNT + 1):
		var d := LevelState.load_level(i)
		_check(d != null, "关卡 %d 资源无法加载" % i)
		if d == null:
			return {"passed": _passed, "failures": _failures}
		_check(d.index == i, "关卡 %d 的 index 字段为 %d" % [i, d.index])
		_check(not d.lesson.strip_edges().is_empty(), "关卡 %d 缺课题文案" % i)
		_check(not d.snow_depth_scale_choices.is_empty() and not d.wind_rotation_choices_deg.is_empty(), "关卡 %d 候选为空" % i)
		for p in d.target_presets:
			_check(p in VALID_PRESETS, "关卡 %d 目标路线未知：%s" % [i, p])
		_check((d.target_presets.size() > 0) == (i > 0), "关卡 %d 目标路线（只有自由模式可为空）" % i)
		defs.append(d)
	_check(LevelState.load_level(-1) == null and LevelState.load_level(6) == null, "越界关卡应返回 null")

	# 自由模式 = 现有默认值（L2 接入后默认行为不变的前提）
	var free := defs[0]
	_check(free.is_free(), "level_free.is_free()")
	_check(free.start_minutes == tuning.start_minutes, "自由模式开局时间应等于 Tuning.start_minutes")
	_check(is_equal_approx(free.weather_weight_clear, tuning.weather_weight_clear)
		and is_equal_approx(free.weather_weight_overcast, tuning.weather_weight_overcast)
		and is_equal_approx(free.weather_weight_storm, tuning.weather_weight_storm), "自由模式天气权重应等于 Tuning")
	_check(free.snow_depth_scale_choices == PackedFloat32Array([1.0]) and is_equal_approx(free.snow_patchiness, 0.0)
		and is_equal_approx(free.snag_density_scale, 1.0) and is_equal_approx(free.wind_speed_offset_kmh, 0.0), "自由模式环境倍率应全部为 1 / 0")

	# 课题固定条件（CORE_GAMEPLAY §8.1 / §8.2）
	# 章节固定条件（CORE_GAMEPLAY §9.5）
	_check(defs[1].theme == "deep_drift" and defs[2].theme == "old_forest" and defs[3].theme == "blowdown"
		and defs[4].theme == "open_flat" and defs[5].theme == "storm_mix", "五章主题按 §9.5 排列")
	_check(defs[1].start_minutes == tuning.full_day_start_minutes and defs[1].start_minutes_hard > defs[1].start_minutes, "第 1 章第 1 阶 10:00 开局，第 10 阶更晚")
	_check(defs[1].wind_speed_offset_kmh < 0.0 and defs[1].snow_depth_scale_choices[0] > 1.0, "第 1 章风偏弱、深雪")
	# R4：第 1 阶是宽裕的教程（10:00），第 2 阶起时间压力立刻回来（13:00 → 第 10 阶 15:00）
	var ch1_starts: Array[int] = []
	for st in range(1, 11):
		ch1_starts.append(LevelState.start_minutes_for(defs[1], LevelState.difficulty_of(st)))
	_check(ch1_starts[0] == 600 and ch1_starts[1] == 780 and ch1_starts[9] == 900, "第 1 章开局：第 1 阶 10:00、第 2 阶 13:00、第 10 阶 15:00（%s）" % str(ch1_starts))
	var mono := true
	for i in range(1, 10):
		mono = mono and ch1_starts[i] >= ch1_starts[i - 1]
	_check(mono, "第 1 章开局时刻逐阶不提前")
	_check(LevelState.start_minutes_for(defs[2], 0.5) == int(round(lerpf(float(defs[2].start_minutes), float(defs[2].start_minutes_hard), 0.5))), "没设第 2 阶开局的章节仍线性")
	_check(not defs[2].has_shovel and defs[2].target_presets == PackedStringArray(["TreeWell"]) and "TreeWell" in defs[2].introduced_presets
		and defs[2].tree_density > 1.0, "第 2 章：没有雪铲、更密的老林、引入并以树井为目标")
	_check(defs[3].start_minutes == 14 * 60 + 20 and defs[3].start_minutes_hard == 15 * 60 + 30,
		"第三章初阶 14:20 开工，末阶 15:30 开工")
	_check(defs[3].rootball_bonus > 0 and defs[3].target_presets == PackedStringArray(["LeanTo", "FallenLog"]), "第三章风倒区同时认可根盘反射火与横干撑顶")
	_check(not ("ridge_valley" in defs[4].shape_choices) and defs[4].target_presets == PackedStringArray(["Quinzhee", "SnowTrench"]), "第 4 章：盆地 / 湖岸，两种浅雪路线都符合课题")
	_check(defs[5].weather_weight_storm > 0.0 and defs[5].weather_weight_clear == 0.0 and not defs[5].has_extra_layer and "cliff_band" in defs[5].shape_choices, "第 5 章：暴风雪、无保暖层、可能有悬崖")
	for i in range(1, 6):
		_check(defs[i].start_minutes_hard >= defs[i].start_minutes and defs[i].night_temp_offset_c_hard <= defs[i].night_temp_offset_c
			and defs[i].wind_speed_offset_kmh_hard >= defs[i].wind_speed_offset_kmh and defs[i].snag_density_scale_hard <= defs[i].snag_density_scale,
			"第 %d 章第 10 阶不比第 1 阶容易（开工、气温、风、柴）" % i)
	for i in range(1, 5):
		_check(defs[i].weather_weight_storm == 0.0, "第 %d 章不应出现暴风雪" % i)

	# 抽取：可复现 + 落在范围内 + 有多样性
	for d in defs:
		var seen_valley := {}
		var seen_rot := {}
		var seen_weather := {}
		var seen_scale := {}
		var in_range := true
		for s in range(1, SAMPLE_SEEDS + 1):
			var a := LevelState.roll_for(d, s)
			var b := LevelState.roll_for(d, s)
			if _sig(a) != _sig(b):
				_failures.append("关卡 %d 种子 %d 两次抽取不同" % [d.index, s])
				in_range = false
				break
			var valleys: Array = Array(d.valley_seeds) if not d.valley_seeds.is_empty() else TerrainHeight.VALLEY_SEEDS
			var rot := float(a["wind_rotation_deg"])
			var rot_ok := false
			for c in d.wind_rotation_choices_deg:
				var diff := absf(wrapf(rot - c, -180.0, 180.0))
				rot_ok = rot_ok or diff <= d.wind_jitter_deg + 0.001
			var w := String(a["weather"])
			var w_weight := {"clear": d.weather_weight_clear, "overcast": d.weather_weight_overcast, "storm": d.weather_weight_storm}
			if not (int(a["valley_seed"]) in valleys) or not rot_ok or not (w in WEATHERS) or float(w_weight[w]) <= 0.0 \
					or not (float(a["snow_depth_scale"]) in Array(d.snow_depth_scale_choices)) \
					or int(a["start_minutes"]) != d.start_minutes:
				_failures.append("关卡 %d 种子 %d 抽取越界：%s" % [d.index, s, str(a)])
				in_range = false
				break
			seen_valley[a["valley_seed"]] = true
			seen_rot[snappedf(rot, 1.0)] = true
			seen_weather[w] = true
			seen_scale[a["snow_depth_scale"]] = true
		_check(in_range, "关卡 %d 抽取全部在范围内且可复现" % d.index)
		var n_weathers := int(d.weather_weight_clear > 0) + int(d.weather_weight_overcast > 0) + int(d.weather_weight_storm > 0)
		_check(seen_valley.size() == (d.valley_seeds.size() if not d.valley_seeds.is_empty() else TerrainHeight.VALLEY_SEEDS.size()), "关卡 %d 应抽到全部山谷" % d.index)
		_check(seen_rot.size() >= mini(d.wind_rotation_choices_deg.size(), 4), "关卡 %d 应抽到全部风向" % d.index)
		_check(seen_weather.size() == n_weathers, "关卡 %d 应抽到天气池里的每种天气" % d.index)
		_check(seen_scale.size() == d.snow_depth_scale_choices.size(), "关卡 %d 应抽到每个雪深档位" % d.index)
	# 不同关卡同一种子不应是同一局（种子与关卡一起哈希）
	var same := 0
	for s in range(1, 51):
		if LevelState.roll_for(defs[2], s)["valley_seed"] == LevelState.roll_for(defs[3], s)["valley_seed"] \
				and LevelState.roll_for(defs[2], s)["wind_rotation_deg"] == LevelState.roll_for(defs[3], s)["wind_rotation_deg"]:
			same += 1
	_check(same < 25, "不同关卡同种子的抽取应基本独立（重合 %d/50）" % same)

	_check_snow_bands(defs, tuning)
	_check_rotation()
	_check_texts(defs, tuning)
	_check_gear(defs, tuning)
	_check_tree_well(tuning)
	_check_course_arrivals(defs, tuning)

	# begin()：章 / 阶 / 第 k 张图
	var r := LevelState.begin(3, 4242)
	_check(LevelState.level != null and LevelState.level.index == 3 and LevelState.game_seed == 4242 and LevelState.stage == 1, "begin(3, 4242) 设置章、种子，默认第 1 阶")
	_check(_sig(r) == _sig(LevelState.roll_for(defs[3], 4242, 0.0)) and _sig(r) == _sig(LevelState.roll), "begin 的结果 = roll_for")
	LevelState.begin(2, -1, 7, 0)
	var s70 := LevelState.game_seed
	LevelState.begin(2, -1, 7, 0)
	_check(LevelState.game_seed == s70 and LevelState.stage == 7, "同一阶同一张图 = 同一个种子（固定图）")
	LevelState.begin(2, -1, 7, 1)
	_check(LevelState.game_seed != s70, "[N] 第 2 张图换种子")
	_check(LevelState.global_stage(2, 7) == 10 and LevelState.global_stage(5, 10) == 43 and LevelState.global_stage(0, 1) == 0, "精简后主线全局编号 1–43")
	_check(LevelState.global_stage(1, 4) == 0 and LevelState.main_stage_count(1) == 3 and LevelState.main_stage_total() == 43, "第一章可选挑战不计入主线总数")
	_check(LevelState.chapter_gate(1) == 3 and LevelState.chapter_gate(2) == 5, "第一章三关开放下一章，其余章规则保留")
	_check(defs[1].main_stages.size() == 3, "第一章有三个独立教学资源")
	for profile: ChapterStage in defs[1].main_stages:
		_check(not profile.lesson.is_empty() and Loc.catalog().has(profile.lesson), "教学课题具备双语译文")
	var stage_one := LevelState.begin(1, 123, 1).duplicate()
	LevelState.apply_world()
	var first_layout := MapLayout.get_layout()
	var stage_two := LevelState.begin(1, 123, 2).duplicate()
	LevelState.apply_world()
	var stage_layout := MapLayout.get_layout()
	var pair: Dictionary = stage_layout.get("camp_pair", {})
	_check(not first_layout.has("camp_pair") and pair.has("near") and pair.has("far"), "相同种子从第一关切到第二关，重新生成双营址")
	if pair.has("near") and pair.has("far"):
		var near_site: Vector2 = pair.near
		var far_site: Vector2 = pair.far
		var near_depth := SnowField.snow_at(near_site.x, near_site.y)
		var far_depth := SnowField.snow_at(far_site.x, far_site.y)
		var presets := ShelterPreset.create_all_presets()
		_check(bool(presets.SnowTrench.validate_site(near_depth, SnowField.slope_at(near_site.x, near_site.y)).ok)
			and near_depth < tuning.snow_depth_cave_min_m, "林边能造雪沟，雪深不足雪洞")
		_check(bool(presets.RaisedCave.validate_site(far_depth, SnowField.slope_at(far_site.x, far_site.y)).ok), "坡脚的雪深与坡度允许高床洞")
	_check(stage_one.start_minutes == 600 and stage_two.start_minutes == 600 and stage_one.wind_speed_offset_kmh == stage_two.wind_speed_offset_kmh and stage_one.night_temp_offset_c == stage_two.night_temp_offset_c, "第二关比较结构时保持温和天气和完整白天")
	_check(LevelState.target_presets() == PackedStringArray(["RaisedCave"]), "第二关目标是高床雪洞")
	LevelState.begin(1, 123, 1)
	LevelState.apply_world()
	_check(MapLayout.get_layout() == first_layout, "同种子退回首关，恢复原地图与出生点")
	LevelState.begin(1, 123, 3)
	LevelState.apply_world()
	_check(not MapLayout.get_layout().has("camp_pair"), "第三关独立过夜，不继承双营址")
	_check(LevelState.roll.start_minutes == 780 and LevelState.lesson().begins_with("3."), "第三关独立过夜，从下午开始")
	LevelState.reset()
	_check(is_equal_approx(LevelState.difficulty_of(1), 0.0) and is_equal_approx(LevelState.difficulty_of(10), 1.0), "难度：第 1 阶 0，第 10 阶 1")
	var easy := LevelState.roll_for(defs[1], 99, 0.0)
	var hard := LevelState.roll_for(defs[1], 99, 1.0)
	_check(int(hard["start_minutes"]) > int(easy["start_minutes"]) and float(hard["night_temp_offset_c"]) < float(easy["night_temp_offset_c"])
		and int(hard["rootball_bonus"]) == int(easy["rootball_bonus"]), "同种子第 10 阶开工更晚、夜更冷")
	LevelState.begin(1, 5, 10)
	LevelState.apply_world()
	_check(MapLayout.DIFFICULTY == 1.0 and MapLayout.rootball_count() == 2, "第 10 阶布局难度 1：树根盘 2 个")
	LevelState.begin(3, 5, 1)
	LevelState.apply_world()
	_check(MapLayout.rootball_count() == 7, "第 3 章第 1 阶风倒区：树根盘 4 + 3 = 7 个")
	LevelState.begin(99, 7)
	_check(LevelState.level.index == 0, "非法章回退到自由模式")
	LevelState.reset()
	_check(TerrainHeight.SNOW_SCALE == 1.0 and TerrainHeight.SNOW_PATCHINESS == 0.0 and TerrainHeight.RECIPE.is_default() and MapLayout.DIFFICULTY == 0.0, "reset() 复位所有旋钮")

	# 命令行
	_check(LevelState.parse_args(PackedStringArray(["--level=3", "--seed=77", "--stage=4"])) == {"level": 3, "seed": 77, "stage": 4}, "--level=3 --seed=77 --stage=4")
	_check(LevelState.parse_args(PackedStringArray(["--level=free"]))["level"] == 0, "--level=free")
	_check(LevelState.parse_args(PackedStringArray(["--level=9", "--seed=x", "--stage=11", "--weather=storm"])) == {"level": -1, "seed": -1, "stage": -1}, "非法参数忽略")

	# 解锁规则（D13：COLD / SAFE 开下一阶；第 5 阶开下一章；第 5 章第 5 阶开自由模式）
	_check(LevelState.unlocks_after(1, 1, "COLD") == {"stage": 2, "chapter": 0, "free": false}, "第 1 阶 COLD → 第 2 阶")
	_check(LevelState.unlocks_after(1, 1, "DANGEROUS") == {"stage": 0, "chapter": 0, "free": false}, "DANGEROUS 不开放")
	_check(LevelState.unlocks_after(1, 3, "COLD") == {"stage": 10, "chapter": 2, "free": false}, "第三主线关通过开放第二章及所有可选挑战")
	_check(LevelState.unlocks_after(1, 0, "SAFE")["chapter"] == 0 and LevelState.unlocks_after(1, 11, "SAFE")["stage"] == 0, "无效关号不能解锁进度")
	_check(LevelState.unlocks_after(2, 5, "SAFE") == {"stage": 6, "chapter": 3, "free": false}, "第 5 阶 → 第 6 阶 + 下一章")
	_check(LevelState.unlocks_after(4, 10, "SAFE") == {"stage": 0, "chapter": 5, "free": false}, "第 10 阶之后没有第 11 阶")
	_check(LevelState.unlocks_after(5, 5, "COLD")["free"] == true and LevelState.unlocks_after(5, 4, "COLD")["free"] == false, "第 5 章第 5 阶开自由模式")
	_check(LevelState.unlocks_after(0, 1, "SAFE") == {"stage": 0, "chapter": 0, "free": false}, "自由模式不开放任何东西")
	return {"passed": _passed, "failures": _failures}


## Later chapters reuse a lesson across a few stages without changing any stage or map identity.
func _check_course_arrivals(defs: Array[LevelDef], t: Tuning) -> void:
	var catalog := Loc.catalog()
	for ch in range(2, LevelState.LEVEL_COUNT + 1):
		var def := defs[ch]
		var phase := 1
		for st in range(1, LevelState.STAGES + 1):
			LevelState.begin(ch, -1, st)
			if st == 3 or st == 5: phase = st
			var source: String = def.lesson if phase == 1 else def.lesson_changes[phase]
			_check(LevelState.lesson() == source and catalog.has(source), "第 %d 章第 %d 阶课题及中文" % [ch, st])
			var action: String = def.stage_actions[phase]
			_check(def.stage_action(st) == action and catalog.has(action), "第 %d 章第 %d 阶首屏起手动作及中文" % [ch, st])
			_check(LevelState.game_seed == LevelState.stage_seed(ch, st, 0)
				and is_equal_approx(LevelState.roll.difficulty, LevelState.difficulty_of(st))
				and LevelState.introduced_presets() == def.introduced_presets, "第 %d 章第 %d 阶沿用地形难度、地图编号与引入屋型" % [ch, st])
		_check(LevelState.main_stage_count(ch) == 10 and LevelState.chapter_gate(ch) == 5, "课题切换不改变十阶及第五阶关口")

	# A fixed seed and the same legal flat site isolate arrival time in both work estimates.
	var early := LevelState.begin(4, 123, 1)
	var middle := LevelState.begin(4, 123, 3)
	var late := LevelState.begin(4, 123, 5)
	_check(early.start_minutes == 720 and middle.start_minutes == 790 and late.start_minutes == 860
		and LevelState.begin(4, 123, 10).start_minutes == 900, "第四章时钟：12:00 → 13:10 → 14:20 → 15:00")
	var sunset := SunModel.sunset_minutes(t.sun_latitude_deg, t.sun_declination_deg, t.solar_noon_minutes)
	var early_light := sunset - int(early.start_minutes)
	var late_light := sunset - int(late.start_minutes)
	var presets := ShelterPreset.create_all_presets()
	var mound: ShelterPreset = presets["Quinzhee"]
	var trench: ShelterPreset = presets["SnowTrench"]
	_check(mound.validate_site(0.6, 3.0).ok and trench.validate_site(0.6, 3.0).ok, "同一处 0.6 m 浅雪平地允许两条路线")
	var early_work := ShelterSite.remaining_minutes(mound, 0, 1.0, "shovel", 1.0, early_light, 0.0, t)
	var late_work := ShelterSite.remaining_minutes(mound, 0, 1.0, "shovel", 1.0, late_light, 0.0, t)
	var trench_work := ShelterSite.remaining_minutes(trench, 0, 1.0, "shovel", 1.0, late_light, 0.0, t)
	_check(is_equal_approx(float(early_work.wait), t.quinzhee_set_minutes) and early_light - float(early_work.total) >= 60.0,
		"早到能等雪凝结并建完普通雪堆屋，还余一小时以上用于探索及采料")
	_check(late_light < float(late_work.total) and late_light - float(trench_work.total) >= 30.0,
		"晚到雪堆屋会跨日落，雪沟还能余半小时以上用于探索及采料")
	# At the chapter gate, a regular trench can accommodate one realistic supply trip and still leave time for the bed.
	var wood_chops := ceili(3.0 / t.wood_per_harvest)
	var bedding_cuts := ceili(3.0 / t.bedding_per_harvest)
	var gather_time := (wood_chops + bedding_cuts * 0.5) * t.gather_minutes
	_check(late_light - trench_work.total - gather_time - 15.0 >= 20.0,
		"第五阶雪沟计入三柴三垫和15分钟探路搬运后，至少留20分钟准备就寝")
	LevelState.reset()

## L2：每关雪深分布符合 CORE_GAMEPLAY §8.2（D5 区间面积，4 个山谷都要满足）。
func _band_fractions(step: float, tuning: Tuning) -> Dictionary:
	var n := 0
	var ge_trench := 0
	var ge_cave := 0
	var ge_raised := 0
	var x := -48.0
	while x <= 48.0:
		var z := -48.0
		while z <= 48.0:
			var s := TerrainHeight.snow_depth_at(x, z)
			n += 1
			if s >= tuning.snow_depth_trench_wall_min_m: ge_trench += 1
			if s >= tuning.snow_depth_cave_min_m: ge_cave += 1
			if s >= tuning.snow_depth_raised_cave_min_m: ge_raised += 1
			z += step
		x += step
	return {"trench": float(ge_trench) / n, "cave": float(ge_cave) / n, "raised": float(ge_raised) / n}

func _check_snow_bands(defs: Array[LevelDef], tuning: Tuning) -> void:
	# D13：每章在真实抽到的图上（第 1 / 10 阶各 4 张）满足本章意图；所有章节都有积雪覆盖
	for ch in range(1, 6):
		var theme := defs[ch].theme
		for st in [1, 10]:
			for k in range(4):
				LevelState.begin(ch, -1, st, k)
				LevelState.apply_world()
				var f := _band_fractions(2.0, tuning)
				var thin := _thin_land_fraction(tuning)
				var tag := "第 %d 章第 %d 阶第 %d 张图（%s ×%.2f）" % [ch, st, k + 1, TerrainHeight.RECIPE.shape, TerrainHeight.SNOW_SCALE]
				_check(thin <= 0.25, tag + "：有积雪覆盖（< 0.3 m 的陆地 %.0f%%）" % (thin * 100.0))
				match theme:
					"deep_drift":
						_check(f["cave"] >= 0.3, tag + "：深雪多（雪洞深度 %.0f%%）" % (f["cave"] * 100.0))
					"old_forest":
						var ge1 := _fraction_at_least(tuning.tree_well_min_snow_m)
						_check(ge1 >= 0.5, tag + "：树井需要的周围积雪（≥ %.1f m）占大半（%.0f%%）" % [tuning.tree_well_min_snow_m, ge1 * 100.0])
					"blowdown":
						_check(f["trench"] >= 0.7, tag + "：雪能挖（雪沟深度 %.0f%%）" % (f["trench"] * 100.0))
					"open_flat":
						_check(f["cave"] <= 0.01 and thin <= 0.2, tag + "：没有雪洞深度、陆地上雪沟处处可挖（洞 %.1f%% / 陆地薄雪 %.0f%%）" % [f["cave"] * 100.0, thin * 100.0])
					"storm_mix":
						_check(f["trench"] >= 0.6, tag + "：至少雪沟可挖（%.0f%%）" % (f["trench"] * 100.0))
	LevelState.reset()

func _thin_land_fraction(tuning: Tuning) -> float:
	var n := 0
	var thin := 0
	var x := -48.0
	while x <= 48.0:
		var z := -48.0
		while z <= 48.0:
			if not TerrainHeight.is_lake_at(x, z):
				n += 1
				if TerrainHeight.snow_depth_at(x, z) < tuning.snow_depth_trench_wall_min_m:
					thin += 1
			z += 4.0
		x += 4.0
	return float(thin) / maxf(n, 1)

## L3：风向 = 整图旋转。旋转后在"同一个地图点"上的高度 / 雪深 / 背风度不变；风向随之转；
## 地形结构相对风不变（迎风坡在上风侧、背风深雪在下风侧）。
func _check_rotation() -> void:
	var r0 := TerrainHeight.ROTATION_DEG
	var wind := load("res://resources/default_wind.tres") as WindData
	var samples: Array[Vector2] = []
	for k in range(40):
		samples.append(Vector2((TerrainHeight.hash2(k, 1, 991) - 0.5) * 92.0, (TerrainHeight.hash2(k, 2, 991) - 0.5) * 92.0))
	TerrainHeight.ROTATION_DEG = 0.0
	var base_h: Array[float] = []
	var base_s: Array[float] = []
	var base_l: Array[float] = []
	for p in samples:
		base_h.append(TerrainHeight.height_at(p.x, p.y))
		base_s.append(TerrainHeight.snow_depth_at(p.x, p.y))
		base_l.append(TerrainHeight.lee_factor_at(p.x, p.y))
	_check(wind.from_octant() == 6, "不旋转时风来自西（W）")
	var expected_octant := {0.0: 6, 90.0: 4, 180.0: 2, 270.0: 0}
	for rot in [90.0, 180.0, 270.0]:
		TerrainHeight.ROTATION_DEG = rot
		var ok := true
		for k in range(samples.size()):
			var w := TerrainHeight.to_world(samples[k])
			var back := TerrainHeight.to_map(w.x, w.y)
			if not back.is_equal_approx(samples[k]) \
					or absf(TerrainHeight.height_at(w.x, w.y) - base_h[k]) > 1e-3 \
					or absf(TerrainHeight.snow_depth_at(w.x, w.y) - base_s[k]) > 1e-3 \
					or absf(TerrainHeight.lee_factor_at(w.x, w.y) - base_l[k]) > 1e-3:
				ok = false
				break
		_check(ok, "旋转 %d°：同一地图点的高度 / 雪深 / 背风度不变，坐标可往返" % int(rot))
		_check(wind.from_octant() == int(expected_octant[rot]), "旋转 %d°：风向罗盘方位 = %s（实际 %s）" % [int(rot), GameRules.wind_abbr(int(expected_octant[rot])), GameRules.wind_abbr(wind.from_octant())])
		# 结构相对风不变：从出生点往上风走 20 m 更高（迎风坡 / 脊线），出生点处背风度 > 0
		var spawn := TerrainHeight.to_world(Vector2(18.0, 8.0))
		var up := wind.get_wind_direction_3d()
		var upwind := spawn + Vector2(up.x, up.z) * 20.0
		_check(TerrainHeight.height_at(upwind.x, upwind.y) > TerrainHeight.height_at(spawn.x, spawn.y), "旋转 %d°：出生点上风方向是更高的迎风脊" % int(rot))
	TerrainHeight.ROTATION_DEG = 0.0
	_check(TerrainHeight.to_world(Vector2(3.0, 4.0)) == Vector2(3.0, 4.0), "不旋转时 to_world 是恒等")
	TerrainHeight.ROTATION_DEG = r0


## L5：文案如实——课题有中文；目标行只依据探测结果与 D5 门槛；报告要点引用本图实测值。
func _check_texts(defs: Array[LevelDef], t: Tuning) -> void:
	for d in defs:
		_check(Loc.catalog().has(d.lesson), "关卡 %d 课题缺中文：%s" % [d.index, d.lesson])
	# 图鉴先教岩檐。真正的营址建议由 BuildMode 在现场给出。
	for k in range(6):
		LevelState.begin(5, -1, 1, k)
		_check(LevelState.target_presets() == PackedStringArray(["RockOverhang"]), "换图保留岩檐课题")
		LevelState.tent_kit = true
		_check(LevelState.target_presets() == PackedStringArray(["Tent"]), "切帐篷后图鉴只优先展示帐篷")
		LevelState.tent_kit = false
	LevelState.begin(4, 1)
	_check(LevelState.target_presets() == PackedStringArray(["Quinzhee", "SnowTrench"]), "第 4 章默认装备允许雪堆屋与雪沟")
	LevelState.reset()
	_check(LevelState.target_presets().is_empty(), "非关卡模式没有目标路线")

	# 目标行：每个 D5 区间一句，且都不写死方位 / 不预设雪洞
	var o0 := GameRules.next_objective({}, t)
	var o1 := GameRules.next_objective({"probed": true, "best_depth": 0.2}, t)
	var o2 := GameRules.next_objective({"probed": true, "best_depth": 0.8}, t)
	var o3 := GameRules.next_objective({"probed": true, "best_depth": 1.7}, t)
	var o4 := GameRules.next_objective({"probed": true, "best_depth": 2.3}, t)
	_check(o0.contains("probe") and not o0.contains("1.5"), "开局目标行：去探，不预设雪洞深度")
	_check(o1.contains("too thin") and o1.contains("lean-to"), "< 0.3 m：太薄，建议倒棚（%s）" % o1)
	_check(o2.contains("trench") and o2.contains("1.5"), "0.3–1.5 m：够雪沟，雪洞要 1.5 m（%s）" % o2)
	_check(o3.contains("snow cave fits") and o3.contains("2.0"), "1.5–2.0 m：能挖雪洞（%s）" % o3)
	_check(o4.contains("raised cave"), "≥ 2.0 m：能挖高床雪洞（%s）" % o4)
	for o in [o0, o1, o2, o3, o4]:
		_check(not (o.contains("east") or o.contains("west")), "目标行不得写死方位（地图会旋转）：%s" % o)

	# 倒棚教训：本图没有雪洞深度时不建议"去找深雪挖洞"
	var lean := {"shelter_type": "LeanTo", "snow_depth_meters": 0.2, "terrain_shelter": 0.8, "completion_ratio": 1.0, "map_max_snow_m": 0.3}
	var rep := NightSimulator.evaluate(lean, t)
	rep["details"]["min_axis"] = "isolation"
	_check(not NightReportText.build(rep, lean, t)["lesson"].contains("cave"), "第 4 关这种图上，倒棚教训不提雪洞")
	lean["map_max_snow_m"] = 2.5
	_check(NightReportText.build(rep, lean, t)["lesson"].contains("cave"), "有深雪的图上，倒棚教训可以建议雪洞")

	# 报告"本关要点"：章节主题 + 实测值 + 判断
	var ctx := {"chapter": 4, "stage": 3, "wind_kmh": 32.0, "night_temp_c": -24.0, "start_minutes": 860, "sunset_minutes": 978.0, "probed_site": true, "entrance_deg": 160.0}
	var facts := {"max_depth": 1.37, "frac_cave": 0.0}
	var trench_recap := NightReportText.level_takeaway("deep_drift", PackedStringArray(["RaisedCave"]), "SnowTrench", "COLD", {"max_depth": 2.3}, {"chapter": 1, "stage": 2}, t)
	_check(trench_recap.contains("reached dawn") and trench_recap.contains("same map"), "首章第二关雪沟过夜：区分过关结果与同图高床练习")
	var ok4 := NightReportText.level_takeaway("open_flat", PackedStringArray(["SnowTrench"]), "SnowTrench", "COLD", facts, ctx, t)
	_check(ok4.contains("118 min") and ok4.contains("cross sunset") and ok4.contains("no settling time") and ok4.contains("Chapter 4") and ok4.contains("stage 3"), "晚开局：对照剩余 118 分钟与普通雪堆屋凝结预算，说明雪沟无需等待")
	var early_ctx := ctx.duplicate()
	early_ctx.start_minutes = 720
	early_ctx["bed_input"] = {"completion_ratio": 1.0}
	early_ctx["completed_at"] = 937.0
	var early_mound := NightReportText.level_takeaway("open_flat", defs[4].target_presets, "Quinzhee", "SAFE", facts, early_ctx, t)
	_check(early_mound.contains("258 min") and early_mound.contains("while the mound set") and early_mound.contains("finished: 41 min") and not early_mound.contains("cross sunset"), "早开局雪堆屋：对比实录完工后剩余 41 分钟与等待时间")
	var flat_ctx := ctx.duplicate()
	flat_ctx["completed_at"] = 1001.0
	flat_ctx["bed_input"] = {"completion_ratio": 1.0}
	flat_ctx["placement_budget"] = {"total": 140.0, "earliest": 160.0, "daylight": 110.0}
	early_ctx["probed_site"] = false
	var unprobed_mound := NightReportText.level_takeaway("open_flat", defs[4].target_presets, "Quinzhee", "SAFE", facts, early_ctx, t)
	_check(not unprobed_mound.contains("depth was luck"), "自己堆起的雪丘不依赖碰巧找到深雪")
	var late_mound := NightReportText.level_takeaway("open_flat", defs[4].target_presets, "Quinzhee", "COLD", facts, flat_ctx, t)
	_check(late_mound.contains("finished 23 min after sunset") and not late_mound.contains("earliest finish"), "已完工的第四章复盘优先交代真实完成时刻")
	flat_ctx.erase("completed_at")
	flat_ctx.bed_input.completion_ratio = 0.4
	var partial := NightReportText.level_takeaway("open_flat", defs[4].target_presets, "Quinzhee", "COLD", facts, flat_ctx, t)
	_check(partial.contains("Unfinished at bedtime") and partial.contains("50 min past sunset") and not partial.contains("while the mound set") and not partial.contains("read the land right"), "未完工的第四章复盘说明工时缺口，不虚构等凝结行动或额外夸赞")
	# R2：结果对 ≠ 过程对
	var ctx2 := ctx.duplicate()
	ctx2["probed_site"] = false
	var lucky := NightReportText.level_takeaway("open_flat", PackedStringArray(["SnowTrench"]), "SnowTrench", "COLD", facts, ctx2, t)
	_check(lucky.contains("never probed") and not lucky.contains("read the land right"), "选对但没在挖的地方探过：不表扬，指出深度是碰巧的（%s）" % lucky)
	ctx2["probed_site"] = true
	ctx2["entrance_deg"] = 95.0
	var side := NightReportText.level_takeaway("open_flat", PackedStringArray(["SnowTrench"]), "SnowTrench", "COLD", facts, ctx2, t)
	_check(side.contains("95°") and not side.contains("read the land right"), "入口侧风：指出角度（%s）" % side)
	var root_ctx := {"chapter": 3, "stage": 1, "probed_site": false, "near_rootball": true, "camp_wind_cover": 0.67,
		"completed_at": 950.0, "sunset_minutes": 978.0, "bed_input": {"has_reflector_wall": true, "firewood_logs": 3.0}}
	var lean_ok := NightReportText.level_takeaway("blowdown", defs[3].target_presets, "LeanTo", "COLD", facts, root_ctx, t)
	_check(lean_ok.contains("root plate") and lean_ok.contains("67%") and lean_ok.contains("reflector was in place") and lean_ok.contains("bedtime: 3") and not lean_ok.contains("probe"), "根盘路线：实测挡风，已搭反射墙，真实备柴")
	var fallen := NightReportText.level_takeaway("blowdown", defs[3].target_presets, "FallenLog", "COLD", facts, root_ctx, t)
	_check(fallen.contains("30 min") and fallen.contains("40 for the root-side") and fallen.contains("28 min") and not fallen.contains("gathered"), "横干撑顶：对比基础工时和实际天光，不编造活动")
	root_ctx["daylight_after_build"] = {"wood": 3, "bedding": 2, "fire": true}
	root_ctx["natural_trunk"] = true
	var prepared := NightReportText.level_takeaway("blowdown", defs[3].target_presets, "FallenLog", "SAFE", facts, root_ctx, t)
	_check(prepared.contains("trunk over the root hollow") and prepared.contains("3 dry logs and 2 bedding bundles") and prepared.contains("lit the fire after building"), "识别同棵倒木的天然根窝，只把实录的完工后日间采集和点火写进复盘")
	var pts: Array[Vector3] = [Vector3(10, 0, 10), Vector3(30, 0, 0)]
	_check(GameRules.probed_near(pts, Vector3(14, 2, 13), 6.0) and not GameRules.probed_near(pts, Vector3(0, 0, -20), 6.0), "选址 6 m 内探过的判定")
	var wrong4 := NightReportText.level_takeaway("open_flat", PackedStringArray(["SnowTrench"]), "BasicCave", "DANGEROUS", facts, ctx, t)
	_check(wrong4.contains("Snow cave") and wrong4.contains("Trench"), "开阔平地硬挖雪洞：指出雪沟更合适（%s）" % wrong4)
	ctx["start_minutes"] = 905
	var blow := NightReportText.level_takeaway("blowdown", PackedStringArray(["LeanTo"]), "None", "DANGEROUS", {"max_depth": 2.0}, ctx, t)
	_check(blow.contains("15:05") and blow.contains("73 min") and blow.contains("no shelter"), "风倒区：引用开工时刻与剩余天光（%s）" % blow)
	var l2 := NightReportText.level_takeaway("hidden_pockets", PackedStringArray(["RaisedCave"]), "RaisedCave", "DANGEROUS", {"max_depth": 2.6, "frac_cave": 0.14}, ctx, t)
	_check(l2.contains("14%") and l2.contains("The shelter type suited this site.") and not l2.contains("read the land right"),
		"隐藏深雪：引用实测深雪面积 14%%，危险结局只肯定选型（%s）" % l2)
	ctx["wind_kmh"] = 52.0
	ctx["night_temp_c"] = -29.0
	var l5 := NightReportText.level_takeaway("storm_mix", PackedStringArray(["LeanTo"]), "LeanTo", "SAFE", {"max_depth": 0.3}, ctx, t)
	_check(l5.contains("52") and l5.contains("-29") and l5.contains("Lean-to"), "暴风雪：引用风速 / 气温 / 目标（%s）" % l5)
	var storm_ctx := ctx.duplicate()
	storm_ctx.merge({"site_depth": 0.25, "camp_wind_cover": 0.69, "rock_wind_cover": 0.36,
		"local_choices": PackedStringArray(["RockOverhang"]), "camp_recommended": "RockOverhang", "bed_input": {"bedding_quality": 0.2}})
	var blank := PackedStringArray()
	var drift_elsewhere := {"max_depth": 3.5}
	var rock := NightReportText.level_takeaway("storm_mix", blank, "RockOverhang", "COLD", drift_elsewhere, storm_ctx, t)
	_check(rock.contains("69%") and rock.contains("rock alone blocked 36%") and rock.contains("cold ground") and not rock.contains("3.5"), "第五章岩檐显示现场遮风、岩体单项、薄床与地面，不引用远处深雪")
	var exposed := NightReportText.level_takeaway("storm_mix", blank, "None", "COLD", drift_elsewhere, storm_ctx, t)
	_check(exposed.contains("Rock overhang") and exposed.contains("lee side of the rock") and not exposed.contains("cave"), "露宿的复盘只推荐当地可搭的岩檐")
	storm_ctx.local_choices = PackedStringArray(["BasicCave", "RockOverhang"])
	storm_ctx.bed_input = {"completion_ratio": 0.4}
	storm_ctx["placement_budget"] = {"earliest": 148.0, "total": 95.0, "daylight": 60.0}
	var late_cave := NightReportText.level_takeaway("storm_mix", blank, "BasicCave", "COLD", drift_elsewhere, storm_ctx, t)
	_check(late_cave.contains("88 min past sunset") and late_cave.contains("Rock overhang fit") and not late_cave.contains("suited this site"), "暴风雪的手选洞物理可放但赶不上日落，给出当时及时的岩檐方案")
	storm_ctx.camp_recommended = ""
	var no_budget := NightReportText.level_takeaway("storm_mix", blank, "BasicCave", "COLD", drift_elsewhere, storm_ctx, t)
	_check(no_budget.contains("88 min past sunset") and not no_budget.contains("fit the estimated") and not no_budget.contains("suited this site"), "没有及时选项时，不把物理上可搭的第一项当推荐")
	storm_ctx["local_choices"] = blank
	storm_ctx["bed_input"] = {"tent_kit": true}
	var no_tent := NightReportText.level_takeaway("storm_mix", blank, "None", "DANGEROUS", drift_elsewhere, storm_ctx, t)
	_check(no_tent.contains("level ground") and not no_tent.contains("workable choice") and not no_tent.contains("cave"), "帐篷专局遇到不可建位置，指明寻找平地，不冒称当前能搭帐篷")
	var tent_input := {"storm_site": true, "tent_kit": true, "shelter_type": "None", "map_max_snow_m": 3.5}
	_check(NightReportText.build(NightSimulator.evaluate(tent_input, t), tent_input, t).lesson.contains("pitch your tent"), "帐篷专局的通用晨报教训不会另建议挖雪沟")
	_check(NightReportText.level_takeaway("free", PackedStringArray(), "None", "SAFE", facts, ctx, t) == "", "自由模式没有本关要点")
	# 真实地图实测：第 4 章（开阔平地）的图上最深雪 < 雪洞门槛（与文案一致）
	LevelState.begin(4, 7)
	LevelState.apply_world()
	var f3 := SnowField.map_facts(t)
	_check(float(f3["max_depth"]) < t.snow_depth_cave_min_m and float(f3["frac_cave"]) == 0.0, "第 4 章实测：没有能挖雪洞的地方（最深 %.2f m）" % float(f3["max_depth"]))
	LevelState.reset()
	_check(SnowField.map_facts(t)["max_depth"] > t.snow_depth_raised_cave_min_m, "复位后缓存失效：基础地图有高床雪洞深度")


## S6：装备是关卡的固定条件；没有雪铲挖雪更慢；防潮垫加地面隔热；非关卡模式 = 旧默认。
func _check_gear(defs: Array[LevelDef], t: Tuning) -> void:
	LevelState.reset()
	_check(LevelState.gear() == {"shovel": true, "pot": true, "layer": true, "pad": false, "hides": false, "wood": 0, "bark": 0, "bedding": 0}, "非关卡模式装备 = 旧默认")
	LevelState.begin(1, 1)
	var g1 := LevelState.gear()
	_check(bool(g1["shovel"]) and bool(g1["layer"]) and bool(g1["pad"]) and int(g1["bark"]) == 2, "第 1 关全套装备 + 2 份桦皮")
	LevelState.begin(5, 1)
	_check(not bool(LevelState.gear()["layer"]) and bool(LevelState.gear()["shovel"]), "第 5 关减配：没有额外保暖层")
	LevelState.reset()
	# 挖雪工具（用户确认：雪铲不是必需品）
	_check(GameRules.dig_tool({"shovel": true}) == "shovel" and GameRules.dig_tool({"shovel": false, "pot": true}) == "pot" and GameRules.dig_tool({"shovel": false, "pot": false}) == "hands", "挖雪工具：雪铲 → 锅 → 徒手")
	_check(is_equal_approx(GameRules.dig_minutes(30.0, true, "pot", t), 30.0 * t.no_shovel_dig_factor) and t.no_shovel_dig_factor > 1.5, "用锅挖：工时 × %.1f" % t.no_shovel_dig_factor)
	_check(GameRules.dig_minutes(30.0, true, "hands", t) > GameRules.dig_minutes(30.0, true, "pot", t), "徒手比用锅更慢")
	_check(is_equal_approx(GameRules.dig_minutes(30.0, true, "shovel", t), 30.0), "有雪铲：工时不变")
	_check(is_equal_approx(GameRules.dig_minutes(30.0, false, "hands", t), 30.0), "不挖雪的庇护所（倒棚 / 树井）不受影响")
	_check(GameRules.dig_dampness("hands", t) > GameRules.dig_dampness("shovel", t), "徒手挖更湿")
	# 地面隔热叠加（用户确认：垫子 / 兽皮是可选加成，枝条随时可用）
	_check(is_equal_approx(GameRules.ground_insulation(true, 0, false, false, t), t.bedding_base_quality), "只有枝条地板：底子 %.2f" % t.bedding_base_quality)
	_check(is_equal_approx(GameRules.ground_insulation(true, 4, false, false, t), 1.0), "不带垫子，多铺 4 捆枝条也能满分")
	_check(is_equal_approx(GameRules.ground_insulation(true, 99, false, false, t), minf(1.0, t.bedding_base_quality + t.bedding_extra_max)), "多铺枝条有上限")
	_check(GameRules.ground_insulation(true, 0, true, false, t) > GameRules.ground_insulation(true, 0, false, false, t), "防潮垫是加成")
	_check(GameRules.ground_insulation(true, 0, false, true, t) > GameRules.ground_insulation(true, 0, false, false, t), "兽皮是加成")
	_check(GameRules.ground_insulation(false, 0, false, false, t) == 0.0 and GameRules.ground_insulation(false, 2, false, false, t) > 0.0, "露天也能铺枝条")
	# 机制如实：防潮垫让隔热分更高（NightSimulator 同一套规则）
	var base := {"shelter_type": "SnowTrench", "snow_depth_meters": 1.0, "terrain_shelter": 0.6, "completion_ratio": 1.0, "bedding_quality": 0.2}
	var with_pad := base.duplicate()
	with_pad["bedding_quality"] = clampf(0.2 + t.sleeping_pad_bedding_bonus, 0.0, 1.0)
	_check(float(NightSimulator.evaluate(with_pad, t)["scores"]["insulation"]) > float(NightSimulator.evaluate(base, t)["scores"]["insulation"]), "带防潮垫的一夜隔热分更高")


## 抽取结果的可比较签名（配方是对象，按描述比较）。
func _sig(r: Dictionary) -> Dictionary:
	var out := r.duplicate()
	out["recipe"] = (r["recipe"] as TerrainRecipe).describe() if r.has("recipe") else ""
	return out

func _fraction_at_least(depth: float) -> float:
	var n := 0
	var k := 0
	var x := -48.0
	while x <= 48.0:
		var z := -48.0
		while z <= 48.0:
			if not TerrainHeight.is_lake_at(x, z):
				n += 1
				if TerrainHeight.snow_depth_at(x, z) >= depth:
					k += 1
			z += 4.0
		x += 4.0
	return float(k) / maxf(n, 1)

## S5 树井：老云杉树冠下积雪更浅（玩法雪深如实）；选址规则；过夜表现；不靠雪铲。
func _check_tree_well(t: Tuning) -> void:
	var saved := OldSpruces.points.duplicate()
	OldSpruces.reset()
	var open_d := SnowField.snow_at(5.0, 5.0)
	OldSpruces.add(Vector2(5.0, 5.0))
	var at_trunk := SnowField.snow_at(5.0, 5.0)
	var at_edge := SnowField.snow_at(5.0 + t.tree_well_canopy_radius_m + 0.1, 5.0)
	_check(is_equal_approx(at_trunk, open_d * (1.0 - t.tree_well_canopy_snow_reduction)), "老云杉树干处积雪 = 开阔积雪 × %.1f（%.2f → %.2f m）" % [1.0 - t.tree_well_canopy_snow_reduction, open_d, at_trunk])
	_check(is_equal_approx(at_edge, TerrainHeight.snow_depth_at(5.0 + t.tree_well_canopy_radius_m + 0.1, 5.0)), "树冠外积雪不受影响")
	_check(is_equal_approx(OldSpruces.nearest(Vector2(6.0, 5.0))["distance"], 1.0), "最近老云杉距离")
	OldSpruces.points = saved
	var tw: ShelterPreset = ShelterPreset.create_all_presets()["TreeWell"]
	_check(bool(tw.validate_site(t.tree_well_min_snow_m + 0.1, 10.0)["ok"]) and not bool(tw.validate_site(t.tree_well_min_snow_m - 0.1, 10.0)["ok"]), "树井：周围积雪 ≥ %.1f m 才能建" % t.tree_well_min_snow_m)
	_check(tw.build_minutes_total < (ShelterPreset.create_all_presets()["SnowTrench"] as ShelterPreset).build_minutes_total, "树井比雪沟省工（地物做了大部分工作）")
	_check(is_equal_approx(GameRules.dig_minutes(tw.build_minutes_total, false, "pot", t), tw.build_minutes_total), "树井不靠雪铲：没有雪铲也不加工时")
	var night := {"shelter_type": "TreeWell", "snow_depth_meters": 1.6, "terrain_shelter": 0.8, "completion_ratio": 1.0, "wind_angle_diff": 160.0,
		"bedding_quality": 1.0, "starting_warmth": 90.0, "prewarmed": false, "roof_thickness_meters": 0.35, "vent_count": 0, "vent_snow_clogged": true}
	var rep := NightSimulator.evaluate(night, t)
	_check(String(rep["outcome"]) != "DANGEROUS", "完工树井 + 厚枝条地板：熬得过去（%s，%s）" % [String(rep["outcome"]), str(rep["scores"])])
	_check(float(rep["scores"]["air"]) >= 80.0, "树井不靠通风管、夜雪也堵不住（Air %d）" % int(rep["scores"]["air"]))
	var cave := night.duplicate()
	cave["shelter_type"] = "RaisedCave"
	cave["snow_depth_meters"] = 2.6
	cave["vent_count"] = 1
	cave["vent_snow_clogged"] = false
	cave["has_cold_pit"] = true
	cave["has_raised_bed"] = true
	cave["roof_thickness_meters"] = 0.45
	_check(float(rep["scores"]["heat"]) < float(NightSimulator.evaluate(cave, t)["scores"]["heat"]), "树井不如深雪高床洞暖（省工的代价）")
	_check(String(rep["notes"][4]).contains("透气") and NightReportText.build(rep, night, t)["rows"][4]["note"].contains("treated as ventilated"), "报告：树井枝条屋顶透气")
