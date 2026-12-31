extends "res://tests/touch.gd"
## Fixed sunset camp, then play through the real touch controls.
func run():
	route="watch"
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-fire-stir-test.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	game.set_process(false)
	var s=game.s
	s.site=0
	s.anchor=Sim.cfg.camps[0]
	s.facing=1
	s.stage=5
	s.footing=s.dig()
	s.pos=s.approach()
	s.pile=Vector3i(4,0,1)
	s.minute=Sim.cfg.sunset
	s.wet=0.25
	await frame(5)
	await click("fire")
	expect(not game.hud.buttons.has("fire"),"no fuel stacking control")
	await capture("lit")
	await click("bed")
	var first:int=s.fire_pause_at()
	print("FIRE watch=",first," forecast=",s.forecast," view=",s.view_factor())
	expect(first>s.minute,"offered watch")
	await capture("bed")
	await click("sleep")
	await frame(18)
	await capture("burn")
	var bright:float=game.valley.flame.get_node("Tongues").scale.y
	await until_pause()
	expect(s.fire_stir and s.minute==first and s.wakes==0,"stir before cold")
	await capture("weak")
	expect(game.valley.exterior and game.valley.flame.get_node("Tongues").scale.y<bright,"flame shrinks in place")
	if s.fire_stir:
		var improved:int=s.stoke_forecast
		await click("wood")
		expect(s.forecast==improved,"preview is exact after payment")
		expect(s.phase==Phase.SLEEP and s.pile.x==1 and s.trips==1,"tend and return to sleep")
		await capture("again")
		await until_pause()
		expect(s.fire_stir,"second fire tending opportunity")
		if s.fire_stir:
			var cold:int=s.forecast
			await click("rest")
			expect(s.phase==Phase.SLEEP and s.pile.x==1,"decline without spending")
			for i in 90:
				if not s.flame() or s.phase!=Phase.SLEEP: break
				await frame(2)
			await capture("embers")
			expect(not game.valley.flame.get_node("Tongues").visible and game.valley.flame.visible,"embers only")
			await until_pause()
			expect(s.wakes==1 and s.minute==cold,"true cold wake at predicted time")
			await capture("cold")
	print("FIRE ",s.events)
	print("FIRE checks=",checks," taps=",count," failures=",errors)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.5).timeout
	quit(1 if errors else 0)

func until_pause():
	for i in 32:
		if game.s.phase!=Phase.SLEEP: break
		await frame(10)
