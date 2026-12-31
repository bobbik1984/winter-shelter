extends RefCounted
# Keep interface strings separate from the energy budget. The original game
# defaults to Chinese. Other locales can replace these keys via TranslationServer.
const ZH = {
	"full_fire":"火还旺 · %s 可添柴", "fading":"火势渐弱", "fire_stir":"门火转小 · 剩 %d 分钟明火",
	"stoke":"添 1 柴再睡 · %d 分", "tend_tip":"继续睡%s  ·  添柴后%s",
	"decline":"让火自然熄灭，继续睡",
	"fire_again":"已添 1 柴，火势回升 · 余 %d 柴", "ready_fire":"%s 可添柴", "burn_left":"%s · 剩 %d 分",
	"watch_tip":"预计 %s 醒来看火", "already_low":"小火 · 回营可添 1 柴", "unaided":"不添柴", "slept":"继续睡", "stock":"备柴 %d",
	"soon":"离天亮还有 %d 分钟", "full":"保暖已满", "air":"铺边空气 %+.1f°C", "total":"净变化  %+.1f / 时",
	"raise":"垒高雪床", "done":"已垒高雪床", "work":"垒高雪床 · %d 分",
	"sill":"床高出入口 %d 厘米", "open":"敞口 · 空气流动",
	"lift":"抬高后  ·  %s", "layer":"低处积冷", "floor":"地面传热",
	"high":"高床避开冷层", "draft":"风正吹过铺位", "low":"冷气贴近床面",
	"back":"背下仍在散热", "damp":"湿衣带走热量", "slow":"身体缓慢散热",
	"gaining":"迎火侧回暖", "dry":"衣湿 %d%%", "warm":"保暖 %+.1f",
	"clear":"通风口已疏通", "blocked":"先疏通风口", "shield":"火光被挡住",
	"zero":"洞口挡住辐射", "weak":"余烬微热", "lit":"门火照到铺位",
	"wall":"反射墙回热", "left":"余 %d 柴", "more":"火至 %s",
	"mat":"厚垫已铺 · 背下散热减缓", "direct":"门火辐射", "heat":"热量路径",
	"lower":"冷气贴近床面。下次在沟里垒高雪床，身下再加铺。",
	"floor_tip":"床下仍在散热，尽量让铺垫保持干燥。",
	"cave_tip":"外出烤火能暖身，洞里靠干衣和铺垫保暖。",
	"trend":"热量明细暂停计时", "saved":"睡时辐射补回 %.1f 点", "risk":"风雪可能堵口",
	"air_loss":"空气散热", "under":"背下导热", "wet":"湿衣散热", "view":"收起",
	"fire_tip":"门火能烘衣。火能照到多少铺位，取决于入口和遮挡。",
	"dry_pad":"干垫减慢散热，这一夜没有冷醒。", "stable":"保暖平稳",
	"warm_hint":"睡前可加铺，起身后也能烤火、烘衣。", "sleeping":"熟睡中",
	"report":"%s · 睡时辐射补回 %.1f 点", "tilt":"铺位挡风 %d%% · 反射回热 %.1f 小时",
	"toast":"通风口被堵 · 先疏通", "back_out":"火边烘衣或烤火，回洞后门火照不到床",
	"mat_thin":"薄垫", "mat_thick":"厚垫", "vent":"留意通风口",
	"short":"%s · %s", "result":"保暖 %+.1f · %s · 余 %d 柴",
	"outside":"保暖 %+.1f · 衣湿 %d%%", "hot":"门火照到身体", "fire_end":"火至 %s · %s · 余 %d 柴"
}
static func t(key:String) -> String:
	var id:="ridge.thermal."+key
	var translated:=String(TranslationServer.translate(id))
	return ZH[key] if translated==id else translated
