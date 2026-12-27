extends RefCounted
## [GAME] First night in the clearing. Derive the prompt from the live episode,
## so moving away or cancelling a preview never consumes a step.
const Sim=preload("res://episode.gd")
const cfg=preload("res://balance.tres")
const Phase=Sim.Phase
const LESSONS=["探雪","选址","取材","筑沟","过夜"]
const USES=["柴能加固沟壁、架起顶梁，也要留些生火。","草垫能隔开冰冷的地面。再留一捆加铺。","取一点桦皮，和干柴一起点火。"]
const WORK=["先挖到雪面下，减少吹到身上的风。","用挖出的雪和枝条，把沟壁垒高。","把草铺在身下，减少地面带走的热量。","横放树枝，撑起沟顶。","盖上积雪，留出门口。"]

static func offer(file:ConfigFile) -> bool:
	return not (file.get_value("ridge","runs",0)>0 or file.get_value("ridge","deep",false) or file.get_value("ridge","lesson_seen",false))

static func step(part:int,id:String,title:String,tip:String,point:=Vector2.INF) -> Dictionary:
	return {"part":part,"id":id,"title":title,"tip":tip,"point":point}

static func timed(title:String,minutes:int) -> String:
	return "%s · %d分" % [title,minutes]

static func guide(s) -> Dictionary:
	if s.asleep or s.phase==Phase.REPORT: return {}
	if s.phase==Phase.PREVIEW:
		if not s.center().is_equal_approx(s.pos):
			return step(1,"origin","回到脚下","蓝图可在身边 %d 米内移动。这次回到探过的点。" % cfg.layout_radius)
		if not is_zero_approx(s.exposure()):
			return step(1,"turn","转动入口","金色是入口，蓝色是风吹去的方向。让两支箭头同向。")
		return step(1,"confirm","确认营址","入口背风了。进森林后，你也能拖动蓝图换位置。")
	if s.phase==Phase.BED:
		if s.pad_option:
			return step(4,"bed_pad",timed("加铺",cfg.bed_minutes),"比较下方的冷醒预报，再用最后一捆草加铺。")
		return step(4,"sleep","入睡","看一眼冷醒预报。门火会熄灭，厚垫能整晚隔冷。")
	if s.site<0:
		var place:Vector2=cfg.camps[0]
		if s.pos.distance_to(place)>cfg.probe_reach:
			return step(0,"guide_walk","走到林边","点金圈走过去。树能挡一部分风，先看看那里的雪。",place)
		if not s.measured(s.pos):
			return step(0,"survey",timed("探雪",cfg.survey_minutes),"停下来探脚下的雪，看看有多深。")
		return step(1,"preview","修建 · 雪沟","雪深 %.2f 米，%s。这里能挖雪沟。" % [Sim.depth(s.pos),s.wind_label(s.pos)])
	if s.stage<5:
		var need:Vector3i=s.remaining()+cfg.fire_cost+Vector3i(0,1,0)-s.pile-s.pack
		for kind in cfg.lesson_supplies.size():
			if need[kind]<=0: continue
			var index:int=cfg.lesson_supplies[kind]
			if s.resource()!=index:
				var point:Vector2=cfg.resources[index][0]
				return step(2,"guide_walk","走到"+s.resource_name(index)+"旁",USES[kind],point+Vector2.DOWN*cfg.pickup_distance)
			var amount:int=s.harvest_amount(index)
			return step(2,"collect",timed(s.verb(index),s.harvest_time(index)),"还需 %d 份%s，这次可取 %d 份。" % [need[kind],Sim.MATERIAL[kind],amount])
	if s.nearby()!=s.site:
		return step(3 if s.stage<5 else 4,"guide_walk","回到营地","点金圈回到雪沟入口。",s.approach())
	if s.pack!=Vector3i.ZERO:
		return step(3,"unload","卸下材料","把材料放在工地。建造和生火都能直接取用。")
	if s.stage<5:
		return step(3,"build",timed("继续施工" if s.stage or s.work_span else "开始施工",s.work_plan().minutes),WORK[s.stage])
	if not s.fire_end:
		return step(4,"fire","点燃门火","在门外生火，火能暖到铺位，也能烘衣。")
	if s.wet>0 and s.flame()>=cfg.dry_minutes:
		return step(4,"dry",timed("烘衣",cfg.dry_minutes),"施工后衣湿 %d%%，先烘干，睡着后散热更慢。" % roundi(100*s.wet))
	return step(4,"bed","查看铺位","进雪沟看看铺位和今晚的冷醒预报。")
