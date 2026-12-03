class_name NightReportText
extends RefCounted

## 把 NightSimulator 的结算（分数 + details + 输入事实）写成玩家可读的英文报告（T2.8 / T3.7）。
## NightSimulator 的 notes 是中文开发者归因（测试依赖），这里是展示层，只用同一批事实，不改规则。

const AXES := [
	["site", "Site & wind"], ["structure", "Structure"], ["insulation", "Insulation"],
	["isolation", "Cold-air isolation"], ["air", "Air"], ["heat", "Heat"],
]

const LESSONS := {
	"site": "Face the entrance away from the wind — the trees lean downwind and the compass needle shows where the wind goes.",
	"structure": "Start digging earlier. When the shadows grow long, you have less than an hour of light.",
	"insulation": "Gather bedding: dry grass and low spruce boughs keep the snow from stealing your heat.",
	"isolation": "Keep the sleeping platform above the low entrance passage. Choose a raised cave when snow depth and time allow; bedding reduces heat loss to snow.",
	"air": "Keep an air vent open in an enclosed snow shelter. Check it after snowfall.",
	"heat": "Probe several spots — deeper snow means thicker walls. Warm up by a fire and drink something hot before you crawl in.",
}

static func build(report: Dictionary, input: Dictionary, t: Tuning) -> Dictionary:
	var scores: Dictionary = report.get("scores", {})
	var d: Dictionary = report.get("details", {})
	var preset := String(input.get("shelter_type", "None"))
	var rows: Array = []
	for a in AXES:
		var key: String = a[0]
		# 中英文共用同一条件与事实；切换语言不切换归因算法。
		var note := _note(key, preset, input, d, t, scores)
		rows.append({"key": key, "label": Loc.t(a[1]), "score": int(round(float(scores.get(key, 0.0)))), "note": note})
	var outcome := String(report.get("outcome", "DANGEROUS"))
	var raw_title := String(report.get("outcome_title", outcome))
	var title := raw_title.split(" (")[0]
	if Loc.is_zh() and raw_title.contains("(") :
		title = raw_title.get_slice("(", 1).trim_suffix(")")
	var min_axis := String(d.get("min_axis", "heat"))
	var conclusion := ""
	match outcome:
		"SAFE": conclusion = Loc.t("You slept through the night and walked out at dawn. Weakest point: %s.") % _label(min_axis)
		"COLD": conclusion = Loc.t("You made it to dawn, shivering. Weakest point: %s.") % _label(min_axis)
		_: conclusion = Loc.t("You would not have survived this night. Main cause: %s.") % _label(min_axis)
	var lesson: String = Loc.t(LESSONS.get(min_axis, ""))
	if preset == "LeanTo":
		if min_axis == "isolation":
			# 只有本图真的有雪洞深度时才建议去挖洞（如实：第 4 关根本没有）
			if float(input.get("map_max_snow_m", 3.0)) >= t.snow_depth_cave_min_m:
				lesson = Loc.t("An open lean-to loses heat to the outside air. Use thick bedding and tend the fire, or choose a cave where snow is deep enough.")
			else:
				lesson = Loc.t("An open lean-to loses heat to the outside air. Use thick bedding and tend the reflector fire.")
		elif min_axis == "heat":
			lesson = Loc.t("The night is %.0f hours long. At %.0f h per log, a lean-to fire needs about %d logs of dry wood stockpiled.") % [
				t.night_duration_hours, t.fire_fuel_hours_per_log, int(ceil(t.night_duration_hours / t.fire_fuel_hours_per_log))]
	if preset == "Tent":
		if min_axis == "heat":
			lesson = Loc.t("A tent loses heat through the canvas and floor. To keep the fire pan alive for %.0f h you need about %d logs inside; stack them during the day.") % [
				t.night_duration_hours, int(ceil(t.night_duration_hours / t.tent_fire_hours_per_log))]
		elif min_axis == "insulation" or min_axis == "isolation":
			lesson = Loc.t("Lay the grass bed and sleep in the bag: a tent alone is only windbreak, not warmth.")
		elif min_axis == "structure":
			lesson = Loc.t("Finish pegging and sealing the tent before dark; an unfinished tent is just fabric in the wind.")
	elif min_axis == "heat" and NightSimulator.wet_fraction(float(input.get("dampness", 0.0)), t) > 0.5:
		lesson = Loc.t("Digging soaks your layers. Dry them by a fire before you crawl in — wet clothes hold almost no heat.")
	elif min_axis == "air" and bool(input.get("vent_snow_clogged", false)):
		lesson = Loc.t("When snow is falling, leave a stick in the vent and poke it clear — or dig a second vent.")
	elif preset == "None":
		lesson = Loc.t("Without any shelter the wind takes your heat all night. Even a half-finished trench is better than nothing.")
	# Global snow depth cannot establish a buildable alternative at the storm camp.
	if bool(input.get("tent_kit", false)) or (bool(input.get("storm_site", false)) and preset == "Tent"):
		lesson = _tent_advice(preset, input)
	elif bool(input.get("storm_site", false)):
		if preset == "RockOverhang":
			lesson = _rock_advice(input, t)
		elif preset == "None":
			lesson = Loc.t("Check the wind and preview a shelter at the spot where you plan to sleep.")
		elif min_axis == "insulation" or min_axis == "isolation":
			lesson = Loc.t("Thicken the bed with dry grass or low spruce boughs.")
		elif min_axis == "structure":
			lesson = Loc.t("Leave time to finish the shelter before you turn in.")
	return {"title": title, "outcome": outcome, "rows": rows, "conclusion": conclusion, "lesson": lesson}

static func _tent_advice(preset: String, bed: Dictionary) -> String:
	if preset != "Tent":
		return Loc.t("Find level ground in the lee to pitch your tent. Peg it before hauling firewood.")
	if not bool(bed.get("tent_bag", false)):
		return Loc.t("Finish the sleeping-bag stage to insulate the tent floor.")
	return Loc.t("Stock dry wood for the chimney stove before bed and feed it when it burns low.")

static func _rock_advice(bed: Dictionary, t: Tuning) -> String:
	if float(bed.get("bedding_quality", 0.0)) < t.bedding_good_threshold:
		return Loc.t("Under the rock, put more dry grass or spruce boughs between your bed and the cold ground.")
	return Loc.t("Keep the thick bed under the rock. Set the fire on the sheltered side, within reach of the bed.")

## Prefer the conditions at the first cold wake, even if the player moved or dried off later.
static func sleeping_conditions(res: Dictionary, last_bed: Dictionary, origin: float, last_preset: String = "") -> Dictionary:
	var sample := last_bed
	var when := Loc.t("%s at the bed")
	for event: Dictionary in res.get("timeline", []):
		if event.has("bed_heat") and event.id in [NightCurve.EV_COLD, NightCurve.EV_CRITICAL]:
			sample = event
			when = Loc.t("%s at the first cold wake")
			break
	if sample.is_empty():
		return {}
	var facts: Dictionary = sample.bed_heat
	var tent := String(sample.get("shelter", last_preset)) == "Tent"
	var heading := when % NightText.clock(origin, float(sample.minute))
	var fire := NightText.fire_at_bed(facts)
	var advice := ""
	if float(facts.wet) > 0.0:
		advice = Loc.t("Dry your layers by the fire before getting into bed.")
	elif bool(facts.thin_bed):
		advice = Loc.t("Finish the sleeping-bag stage to insulate the tent floor.") if tent else Loc.t("Thicken the bed with dry grass or low spruce boughs.")
	elif facts.reach == "outside":
		advice = Loc.t("Use the outside fire to warm up before getting into bed.")
	elif tent and facts.state != "burning":
		advice = Loc.t("Stock dry wood for the chimney stove before bed and feed it when it burns low.")
	elif facts.state == "wind":
		advice = Loc.t("Place the fire in the lee, within reach of the bed.")
	elif facts.state in ["out", "unlit"]:
		advice = Loc.t("When the fire burns low, use the wood already at your shelter to feed it.") if int(facts.wood_left) > 0 else Loc.t("Stock more dry wood beside the shelter before bed, ready to add at the next fire watch.")
	return {"text": heading + " · " + NightText.bed_heat(facts).replace("\n", "  "), "fire": heading + " · " + fire, "advice": advice}

## First chapter, second stage. Rebuild text from the recorded night on every language switch.
static func camp_story(res: Dictionary, input: Dictionary, origin: float, first_sleep: Dictionary, lesson: String) -> Dictionary:
	var events: Array = res["timeline"]
	var wake: Dictionary = {}
	var response := ""
	for i in events.size():
		var event: Dictionary = events[i]
		if event["kind"] != "event" or event["id"] not in [NightCurve.EV_COLD, NightCurve.EV_CRITICAL]:
			continue
		wake = event
		if i + 1 < events.size() and events[i + 1]["kind"] == "action":
			var action := String(events[i + 1]["id"])
			response = Loc.t("went back to sleep") if action == NightCurve.ACT_SLEEP else NightText.action_done(action)
		break
	var start := Loc.t("Stayed up without sleeping")
	if not first_sleep.is_empty():
		start = Loc.t("%s · Fell asleep at %d warmth") % [NightText.clock(first_sleep["clock"], 0), int(first_sleep["warmth"])]
	var middle := Loc.t("No cold wake · lowest warmth %d") % int(res["min_warmth"])
	if not wake.is_empty():
		middle = Loc.t("%s · %s at %d warmth") % [NightText.clock(origin, wake["minute"]), NightText.event_short(wake["id"]), int(wake["warmth"])]
		if not response.is_empty():
			middle += " → " + response
	var elapsed := float(res["elapsed_minutes"])
	var dawn := elapsed >= float(res["duration_minutes"]) and not bool(res["suffocated"])
	var end_fmt := Loc.t("%s · Dawn, warmth %d") if dawn else Loc.t("%s · Night ended, warmth %d")
	var ending := end_fmt % [NightText.clock(origin, minf(elapsed, res["duration_minutes"])), int(res["end_warmth"])]
	var story := _camp_advice(res, input, wake, first_sleep.is_empty(), lesson, origin)
	story["moments"] = [start, middle, ending]
	return story

static func _camp_advice(res: Dictionary, input: Dictionary, wake: Dictionary, stayed_up: bool, lesson: String, origin: float) -> Dictionary:
	var preset := String(wake.get("shelter", input.get("shelter_type", "None")))
	var reason := Loc.t("No sleep was interrupted by the cold on this run.") if wake.is_empty() else Loc.t("Your warmth reached the cold-wake threshold while you slept.")
	var next_try := lesson
	if bool(res["suffocated"]):
		reason = Loc.t("You woke short of air. The vent was still closed when the night ended.")
		next_try = Loc.t("Open an air passage before you go back to sleep.")
	elif stayed_up:
		reason = Loc.t("You stayed awake, so there was no sleep for the cold to interrupt.")
	elif bool(wake.get("wet", false)):
		reason = Loc.t("Your clothes were wet when the cold woke you. They kept drawing heat from you.")
		next_try = Loc.t("Dry your layers by the fire before getting into bed.")
	elif preset == "None" and not wake.is_empty():
		reason = Loc.t("You were sleeping in the open when the cold woke you.")
		next_try = _tent_advice(preset, input) if bool(input.get("tent_kit", false)) else Loc.t("Probe the shallow snow at the forest edge and build a trench there.")
	elif bool(wake.get("unfinished", false)):
		reason = Loc.t("You went to sleep with the shelter unfinished. It offered less protection when you woke cold.")
		next_try = Loc.t("Leave time to finish the shelter before you turn in.")
	elif wake.has("fire_out_at"):
		reason = Loc.t("The fire went out at %s. It was no longer warming your bed when you woke cold.") % NightText.clock(origin, wake["fire_out_at"])
		next_try = Loc.t("Stock more dry wood beside the shelter before bed, ready to add at the next fire watch.")
		if int(wake["wood_left"]) > 0:
			next_try = Loc.t("When the fire burns low, use the wood already at your shelter to feed it.")
	elif preset == "SnowTrench":
		reason = Loc.t("One end of the trench was open, allowing heat to escape.")
		next_try = Loc.t("Try the deep drift beyond the ridge. Dig a raised cave and compare the lowest warmth.")
	elif preset == "RaisedCave" and wake.is_empty() and bool(input.get("has_raised_bed", false)) and bool(input.get("has_cold_pit", false)):
		reason = Loc.t("The raised bed kept you above the cold air collecting in the lower passage.")
		next_try = Loc.t("Try the forest-edge trench. Use the shorter build to collect bedding nearby.")
	return {"reason": reason, "next_try": next_try}

## D12 / L5 / D13 报告"本关要点"：本章主题的固定条件（用本图实测值）+ 对玩家选择的判断。
## theme = LevelDef.theme；facts = SnowField.map_facts()；targets = LevelState.target_presets()；
## ctx 包含天气与时钟；已测营址另带 bed_input、挡风比例、完工/采集记录及经现场校验的 local_choices。
static func level_takeaway(theme: String, targets: PackedStringArray, preset: String, outcome: String,
		facts: Dictionary, ctx: Dictionary, t: Tuning) -> String:
	if theme == "free":
		return ""
	var head := Loc.t("Chapter %d · stage %d — ") % [int(ctx.get("chapter", 0)), int(ctx.get("stage", 1))]
	var bed: Dictionary = ctx.get("bed_input", {})
	if theme == "storm_mix":
		return head + _storm_camp(preset, ctx, bed, t)
	if bool(bed.get("tent_kit", false)):
		return head + _tent_advice(preset, bed)
	if theme == "blowdown":
		return head + _blowdown_camp(preset, ctx, bed)
	var mx := float(facts.get("max_depth", 0.0))
	var names := Records.preset_names()
	var target_names: Array[String] = []
	for p in targets:
		target_names.append(String(names.get(p, p)))
	var target_text := " / ".join(target_names)
	var cond := ""
	match theme:
		"deep_drift":
			cond = Loc.t("Deep snow (up to %.1f m) and a %d km/h wind: dig into the lee slope, entrance away from the wind.") % [mx, int(round(float(ctx.get("wind_kmh", 0.0))))]
		"old_forest":
			var cave: ShelterPreset = ShelterPreset.create_all_presets()["BasicCave"]
			var cave_min := roundi(ShelterSite.remaining_minutes(cave, 0, 1.0, "pot", 1.0, INF, 0.0, t).total)
			var tw_min := int(round((ShelterPreset.create_all_presets()["TreeWell"] as ShelterPreset).build_minutes_total))
			cond = Loc.t("With a pot, a basic cave takes about %d min in daylight; clearing a natural tree well takes about %d.") % [cave_min, tw_min]
		"hidden_pockets":
			cond = Loc.t("Only %d%% of this valley had snow deep enough for a cave (≥ %.1f m), in a few lee pockets. Probing finds them.") % [
				int(round(float(facts.get("frac_cave", 0.0)) * 100.0)), t.snow_depth_cave_min_m]
		"open_flat":
			var mound: ShelterPreset = ShelterPreset.create_all_presets()["Quinzhee"]
			var budget := ShelterSite.remaining_minutes(mound, 0, 1.0, "shovel", 1.0, INF, 0.0, t)
			if ctx.has("start_minutes") and ctx.has("sunset_minutes"):
				var light := roundi(float(ctx.sunset_minutes) - float(ctx.start_minutes))
				cond = Loc.t("You started with %d min of light. A standard snow mound needs about %d min of daylight work and %d min to set.") % [light, roundi(budget.total - budget.wait), roundi(budget.wait)]
				if float(ctx.sunset_minutes) - float(ctx.start_minutes) < float(budget.total):
					cond += " " + Loc.t("Even starting immediately with materials ready, the standard mound would cross sunset.")
			else:
				cond = Loc.t("No snow here was deeper than %.1f m; a cave needs %.1f m. A trench works from %.1f m.") % [mx, t.snow_depth_cave_min_m, t.snow_depth_trench_wall_min_m]
			if preset == "Quinzhee" and float(bed.get("completion_ratio", 0.0)) >= 1.0:
				cond += " " + Loc.t("You could gather bedding while the mound set.")
			elif preset == "SnowTrench":
				cond += " " + Loc.t("Your trench needed no settling time.")
			var timing := _build_timing(ctx, bed) if preset != "None" else ""
			if not timing.is_empty():
				cond += " " + timing
		_:
			return ""
	var good := outcome == "SAFE" or outcome == "COLD"
	var verdict := ""
	if preset == "None":
		verdict = Loc.t("You had no shelter at all.")
	elif preset in targets:
		if not good:
			verdict = Loc.t("The shelter type suited this site.")
		else:
			# R2：结果对 ≠ 过程对。雪庇护所要在选址处探过雪；入口要背风（≥ 120°）。
			var needs_depth_probe := preset in ["SnowTrench", "BasicCave", "RaisedCave"]
			var entrance := float(ctx.get("entrance_deg", 180.0))
			if needs_depth_probe and not bool(ctx.get("probed_site", true)):
				verdict = Loc.t("Right shelter, but you never probed where you dug — the depth was luck. Probe before you dig.")
			elif entrance < 120.0:
				verdict = Loc.t("Right shelter, but the entrance was only %d° away from the wind — face it fully downwind (120°+).") % int(round(entrance))
			elif theme != "open_flat" or (float(bed.get("completion_ratio", 1.0)) >= 1.0 and
					float(ctx.get("completed_at", -1.0)) <= float(ctx.get("sunset_minutes", INF))):
				verdict = Loc.t("You read the land right.")
	elif good:
		verdict = Loc.t("You reached dawn in your %s. To try this lesson on the same map, build a %s.") % [String(names.get(preset, preset)), target_text]
	else:
		verdict = Loc.t("%s was the harder road here; %s fits these conditions.") % [String(names.get(preset, preset)), target_text]
	return head + cond if verdict.is_empty() else head + cond + ("" if Loc.is_zh() else " ") + verdict

static func _blowdown_camp(preset: String, ctx: Dictionary, bed: Dictionary) -> String:
	var lines: Array[String] = []
	match preset:
		"LeanTo":
			if bool(ctx.get("near_rootball", false)):
				lines.append(Loc.t("You placed the lean-to beside the root plate."))
			else:
				lines.append(Loc.t("The bed faced the open side of the lean-to."))
			if ctx.has("camp_wind_cover"):
				lines.append(Loc.t("Wind shelter at the bed: %d%%.") % roundi(100.0 * float(ctx.camp_wind_cover)))
			if bed.has("has_reflector_wall"):
				if bool(bed.has_reflector_wall):
					lines.append(Loc.t("The reflector was in place."))
				else:
					lines.append(Loc.t("The reflector was unfinished at bedtime."))
			if bed.has("firewood_logs"):
				lines.append(Loc.t("Spare dry logs at bedtime: %d.") % roundi(float(bed.firewood_logs)))
		"FallenLog":
			var presets := ShelterPreset.create_all_presets()
			var trunk: ShelterPreset = presets["FallenLog"]
			var root: ShelterPreset = presets["LeanTo"]
			var work := [roundi(trunk.build_minutes_total), roundi(root.build_minutes_total)]
			if bool(ctx.get("natural_trunk", false)):
				lines.append(Loc.t("You used the trunk over the root hollow. With materials ready in daylight, its roof takes %d min; a lean-to at the root plate takes %d.") % work)
			else:
				lines.append(Loc.t("The trunk carried the roof. Daylight work with materials ready: %d min for this shelter, %d for the root-side lean-to.") % work)
		_:
			if ctx.has("start_minutes") and ctx.has("sunset_minutes"):
				var light := roundi(float(ctx.sunset_minutes) - float(ctx.start_minutes))
				lines.append(Loc.t("You started at %s with %d min of daylight.") % [NightText.clock(float(ctx.start_minutes), 0.0), light])
			if preset == "None":
				lines.append(Loc.t("You had no shelter at all."))
			else:
				lines.append(Loc.t("You spent the night in your %s.") % String(Records.preset_names().get(preset, preset)))
			lines.append(Loc.t("At a fallen tree, check the lee of the root plate for a fire or use the trunk to support a roof."))
	if preset in ["LeanTo", "FallenLog"]:
		var timing := _build_timing(ctx, bed)
		if not timing.is_empty():
			lines.append(timing)
	var done := float(ctx.get("completed_at", -1.0))
	if done >= 0.0 and done < float(ctx.get("sunset_minutes", done)) and preset in ["LeanTo", "FallenLog"]:
		var gathered: Dictionary = ctx.get("daylight_after_build", {})
		if int(gathered.get("wood", 0)) > 0 or int(gathered.get("bedding", 0)) > 0:
			lines.append(Loc.t("Before sunset you then gathered %d dry logs and %d bedding bundles.") % [int(gathered.get("wood", 0)), int(gathered.get("bedding", 0))])
		if bool(gathered.get("fire", false)):
			lines.append(Loc.t("You lit the fire after building, while it was still light."))
	return " ".join(lines)

static func _build_timing(ctx: Dictionary, bed: Dictionary) -> String:
	var done := float(ctx.get("completed_at", -1.0))
	if done >= 0.0 and ctx.has("sunset_minutes"):
		var light := float(ctx.sunset_minutes) - done
		if light >= 0.0:
			return Loc.t("Daylight left when you finished: %d min.") % roundi(light)
		return Loc.t("You finished %d min after sunset.") % ceili(-light)
	if float(bed.get("completion_ratio", 1.0)) >= 1.0:
		return ""
	var budget: Dictionary = ctx.get("placement_budget", {})
	if budget.has("earliest") and budget.has("daylight") and float(budget.earliest) > float(budget.daylight):
		return Loc.t("Unfinished at bedtime. At placement, work and gathering alone put the earliest finish about %d min past sunset.") % ceili(float(budget.earliest) - float(budget.daylight))
	return Loc.t("The shelter was unfinished at bedtime.")

static func _storm_camp(preset: String, ctx: Dictionary, bed: Dictionary, t: Tuning) -> String:
	var wind := roundi(float(ctx.get("wind_kmh", t.wind_speed_kmh)))
	var temp := roundi(float(ctx.get("night_temp_c", t.temp_at_night_c)))
	var lines: Array[String] = [Loc.t("Storm: %d km/h wind, %d °C.") % [wind, temp]]
	var options := PackedStringArray(ctx.get("local_choices", []))
	var recommended := String(ctx.get("camp_recommended", ""))
	var tent := preset == "Tent" or bool(bed.get("tent_kit", false)) or options == PackedStringArray(["Tent"])
	if ctx.has("site_depth"):
		lines.append(Loc.t("Snow at this site: %.1f m.") % float(ctx.site_depth))
	if ctx.has("camp_wind_cover"):
		lines.append(Loc.t("Wind shelter at the bed: %d%%.") % roundi(100.0 * float(ctx.camp_wind_cover)))
	if preset != "None":
		var timing := _build_timing(ctx, bed)
		if not timing.is_empty():
			lines.append(timing)
	if preset == "RockOverhang":
		if ctx.has("rock_wind_cover"):
			lines.append(Loc.t("The rock alone blocked %d%% of the wind at the bed.") % roundi(100.0 * float(ctx.rock_wind_cover)))
		lines.append(_rock_advice(bed, t))
	elif tent:
		lines.append(_tent_advice(preset, bed))
	else:
		var names := Records.preset_names()
		if preset == "None":
			lines.append(Loc.t("You had no shelter at all."))
		else:
			lines.append(Loc.t("You spent the night in your %s.") % String(names.get(preset, preset)))
	var late := float(ctx.get("completed_at", -1.0)) > float(ctx.get("sunset_minutes", INF))
	var budget: Dictionary = ctx.get("placement_budget", {})
	var over_budget := budget.has("earliest") and budget.has("daylight") and float(budget.earliest) > float(budget.daylight)
	if not tent and recommended in options and recommended != preset and (preset not in options or late or over_budget):
		lines.append(Loc.t("At placement, %s fit the estimated daylight budget here.") % String(Records.preset_names().get(recommended, recommended)))
		if recommended == "RockOverhang":
			lines.append(Loc.t("Build against the lee side of the rock and save boughs for the cold ground."))
	elif preset == "None" and not tent and recommended not in options:
		lines.append(Loc.t("Check the wind and preview a shelter at the spot where you plan to sleep."))
	return " ".join(lines)

static func _label(key: String) -> String:
	for a in AXES:
		if a[0] == key:
			return Loc.t(String(a[1]))
	return key

static func _note(key: String, preset: String, i: Dictionary, d: Dictionary, t: Tuning, report_scores: Dictionary = {}) -> String:
	var is_snow := preset in NightSimulator.SNOW_TYPES
	var lean := preset in NightSimulator.FRAME_TYPES
	var tent := preset == "Tent"
	var none := not (is_snow or lean or tent)
	var angle := float(i.get("wind_angle_diff", 90.0))
	var completion := float(i.get("completion_ratio", 0.0))
	match key:
		"site":
			if none:
				return Loc.t("No shelter — exposed to the %d km/h wind all night.") % int(float(i.get("wind_speed_kmh", t.wind_speed_kmh)))
			if tent:
				if angle < 60.0:
					return Loc.t("The tent door faced into the wind (%d°): the fabric flapped and drafts cut through all night.") % int(angle)
				if angle < 120.0:
					return Loc.t("The tent door was side-on to the wind (%d°); gusts pressed the fabric in now and then.") % int(angle)
				return Loc.t("The tent door was leeward (%d°); the fabric blocked the worst of the wind.") % int(angle)
			if angle < 60.0:
				return Loc.t("The entrance faced into the wind (%d°): drafts and drifting snow all night.") % int(angle)
			if angle < 120.0:
				return Loc.t("The entrance was side-on to the wind (%d°); gusts cut in now and then.") % int(angle)
			return Loc.t("The entrance was leeward (%d°); the wind passed over you.") % int(angle)
		"structure":
			if none:
				return Loc.t("Nothing was built.")
			if tent:
				if completion < 0.999:
					return Loc.t("Only %d%% of the tent was up — the door or pegging was unfinished.") % int(completion * 100.0)
				return Loc.t("Tent pitched, pegged and sealed; canvas has no snow body or reflector wall to hold heat.")
			if bool(d.get("invalid_snow_depth", false)):
				return Loc.t("The snow here (%.1f m) was too shallow for this shelter.") % float(i.get("snow_depth_meters", 0.0))
			if completion < 0.999:
				return Loc.t("Only %d%% finished — it wasn't closed up before night.") % int(completion * 100.0)
			if preset == "TreeWell":
				return Loc.t("The spruce's own boughs made the roof; %.1f m of snow around the trunk made the walls.") % float(i.get("snow_depth_meters", 0.0))
			if is_snow:
				return Loc.t("Roof thickness %.2f m; snow depth %.1f m. Structure score includes completion and depth.") % [float(i.get("roof_thickness_meters", 0.0)), float(i.get("snow_depth_meters", 0.0))]
			return Loc.t("The frame and roof were finished. Fire reflection depends on the shelter type.")
		"insulation":
			var b := float(i.get("bedding_quality", 0.0))
			if b < 0.2:
				return Loc.t("No bedding: you lay on the snow and it drew the heat out of you.")
			if b >= 0.8:
				return Loc.t("Thick bough and grass bedding reduced heat loss into the snow.")
			return Loc.t("Thin bedding — the cold crept up by morning.")
		"isolation":
			if lean:
				return Loc.t("An open shelter loses warm air; thick bedding and an external fire reduce heat loss.")
			if tent:
				return Loc.t("No cold-air pit: the grass bed and sleeping bag kept you off the ground, but the tent floor still conducts cold.")
			if none:
				return Loc.t("No raised sleeping platform separates the bed from cold air near the ground.")
			if preset == "TreeWell":
				return Loc.t("You slept at the bottom of the well with the cold air; a thick bough floor is what kept it off you.")
			var pit := bool(i.get("has_cold_pit", false))
			var bed := bool(i.get("has_raised_bed", false))
			if pit and bed:
				return Loc.t("The sleeping platform is above the low passage and cold-air sump.")
			if pit:
				return Loc.t("A cold-air pit, but the bed wasn't raised — cold air still reached you.")
			return Loc.t("The sleeping floor is level with the entrance passage. This design has no raised platform; colder air can reach the bedding.")
		"air":
			if tent:
				return Loc.t("The chimney and ventilation openings must stay clear; ventilation also carries heat away.")
			if preset == "TreeWell":
				return Loc.t("This bough roof is treated as ventilated in the game; it has no snow-vent blockage event.")
			if not is_snow:
				return Loc.t("The open structure is treated as ventilated; it also loses warm air.")
			if int(i.get("vent_count", 0)) <= 0:
				return Loc.t("No vent: CO₂ and moisture built up inside. Dangerous.")
			if bool(i.get("vent_snow_clogged", false)):
				return Loc.t("Snow can partly block this vent. Clear it if a blockage event occurs.")
			return Loc.t("The vent kept the air fresh.")
		"heat":
			var s := ""
			if tent:
				if not bool(i.get("fire_lit", false)):
					s = Loc.t("No fire in the pan: the tent only broke the wind, so you kept losing heat all night.")
				elif bool(d.get("fire_reaches_dawn", false)):
					s = Loc.t("The stove has a theoretical fuel budget of %.0f hours; while burning, it slows heat loss in the tent.") % float(d.get("fuel_hours", 0.0))
				else:
					s = Loc.t("The fire pan ran out around %s; without that small heat the tent cooled for the rest of the night.") % String(d.get("fire_out_clock", "midnight"))
			elif is_snow:
				var depth := float(i.get("snow_depth_meters", 0.0))
				var heat_score := float(report_scores.get("heat", 100.0))
				s = Loc.t("Snow depth %.1f m contributes to insulation. No fire burns inside this snow shelter.") % depth
				if heat_score < t.safe_min_axis and depth < t.snow_depth_raised_cave_min_m + 0.4:
					s = Loc.t("Only %.1f m of snow: thin walls let the heat leak out. Deeper snow (2.4 m+) means a warmer night.") % depth
				if bool(i.get("prewarmed", false)):
					s += Loc.t(" A fire and hot water before bed helped.")
				elif heat_score < t.safe_min_axis:
					s += Loc.t(" A fire and a hot drink before bed would have helped.")
			elif lean:
				if not bool(i.get("fire_lit", false)):
					s = Loc.t("No fire in an open lean-to: a long, bitter night.")
				elif bool(d.get("fire_reaches_dawn", false)):
					s = Loc.t("The reflector fire has a theoretical fuel budget of %.0f hours.") % float(d.get("fuel_hours", 0.0))
				else:
					s = Loc.t("The wood ran out around %s; the rest of the night was bitter.") % String(d.get("fire_out_clock", "midnight"))
			else:
				s = Loc.t("Nothing kept your heat in.")
			var wf := NightSimulator.wet_fraction(float(i.get("dampness", 0.0)), t)
			if wf >= 0.99:
				s += Loc.t(" Your clothes were wet at bedtime, reducing their insulation.")
			elif wf > 0.01:
				s += Loc.t(" Your clothes were damp at bedtime, which cost you some warmth.")
			var w := float(i.get("starting_warmth", 100.0))
			if w < t.warmth_tier_warm:
				s += Loc.t(" You went to bed already chilled (%d/100).") % int(w)
			return s
	return ""
