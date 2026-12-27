extends "res://tests/touch.gd"

func inspect_atlas():
	var hud=game.hud
	var page:=Rect2(Vector2.ZERO,hud.size)
	var ground:=Rect2(hud.relief.position,hud.relief.size)
	expect(game.map_open and hud.relief.visible and not game.valley.visible,"exclusive fullscreen map")
	expect(ground.grow(1).encloses(page),"relief covers viewport")
	expect(page.encloses(hud.atlas_area),"all four valley corners visible")
	expect(hud.atlas_area.size.y>hud.size.y*0.84,"large usable map")
	for id in game.chart_points():
		expect(hud.buttons.has(id) and not hud.route_card.intersects(hud.buttons[id]),"touch landmark clear of itinerary "+id)
	check_layout()

func run():
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-wind-map-test.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	game.set_process(false)
	dt=1.0/30
	await frame(5)
	for n in 2:
		if n: game.retry(true)
		route="deep" if n else "valley"
		await frame(5)
		var start:int=game.s.minute
		var p:Vector2=game.s.pos
		await click("map")
		var wave:float=game.valley.land.wave
		inspect_atlas()
		await capture("open")
		await click("grove13")
		inspect_atlas()
		await capture("route")
		tap(game.hud.chart_origin+Vector2(100,150))
		await frame(2)
		expect(not game.choice and game.plan.is_empty() and not game.hud.buttons.has("go"),"dismiss route")
		await click("zoommap")
		for id in game.chart_points():
			await click(id)
			inspect_atlas()
			expect(game.choice==id,"hit "+id)
		await click("grove19")
		await capture("full")
		expect(game.valley.land.wave==wave,"paused branches while reading map")
		await click("close")
		expect(game.valley.visible and not game.hud.relief.visible and game.s.pos==p and game.s.minute==start,"return without moving or spending time")
		print("ATLAS ",route," page=",game.hud.size," area=",game.hud.atlas_area)
	# An outer-valley shelter cannot be silently clamped onto the local map.
	for i in 24:
		game.s.pos=Vector2(-38-i%6*3,6+floori(i/6.0)*3)
		game.s.survey()
		game.s.layout(0)
		if game.s.confirm(): break
		game.s.cancel()
	expect(game.s.site==0 and game.s.footing>0 and game.s.outside_core(game.s.approach()),"confirmed measured outer shelter")
	game.s.pos=Vector2.ZERO
	await frame(2)
	await click("map")
	expect(not game.choice and not game.hud.buttons.has("camp0"),"remote shelter not misplaced on core map")
	await click("zoommap")
	await click("camp0")
	expect(game.choice=="camp0" and game.hud.buttons.has("go"),"remote shelter accessible on valley map")
	await click("close")
	game.retry(true)
	var s=game.s
	s.pos=Vector2(-5.7,-1.9)
	s.minute=int(Sim.cfg.fronts[0].y)
	game.valley.yaw=deg_to_rad(39)
	game.valley.zoom=13.2
	game.hud.visible=false
	await frame(35)
	var land=game.valley.land
	expect(land.tree_push.dot(-s.active_wind().normalized())>1.0,"gust follows actual valley wind")
	var tree=game.valley.trees[0]
	var base:Transform3D=tree.global_transform
	var film:=OS.get_cmdline_user_args().has("--film")
	var folder:=ProjectSettings.globalize_path("res://../wind/")
	if film: DirAccess.make_dir_recursive_absolute(folder)
	var wf:Vector2=s.active_wind()
	var lee:Vector2=Sim.cfg.rocks.front()-wf
	var profile:Vector2=s.terrain_cover(lee,wf)
	var rock_band:int=land.exposure_band(s,lee,wf)
	expect(profile.y>0 and rock_band>0,"lee of outcrop reduces crown travel")
	var counts:={}
	var steepest:=0.0
	var best:=0
	for item in land.live_trees:
		var at:=Vector2(item.position.x,item.position.z)
		var band:int=land.exposure_band(s,at,wf)
		counts[band]=counts.get(band,0)+1
		best=maxi(best,band)
		steepest=maxf(steepest,s.terrain_cover(at,wf).x)
		if item.material_override!=land.wind_bands[band]: expect(false,"incorrect terrain response")
	expect(steepest>0 and counts.has(0) and best>0,"both exposed and sheltered trees in scene")
	var exposed:float=land.wind_bands[0].get_shader_parameter("reach")
	var sheltered:float=land.wind_bands[best].get_shader_parameter("reach")
	expect(sheltered>0 and sheltered<exposed,"attenuation is partial and monotonic")
	print("CANOPY bands=",counts," slope=",steepest," open=",exposed," lee=",sheltered)
	var initial:float=land.wave
	var gpu:=0.0
	for i in (150 if film else 60):
		await frame(1)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if film and root.get_texture().get_image().save_jpg(folder+"%04d.jpg"%i,0.95)!=OK: errors+=1
	expect(land.wave>initial and tree.global_transform==base,"animation keeps root stationary")
	s.weather_id=2
	s.wind_after=wf.orthogonal()
	s.minute=Sim.cfg.wind_shift_minute
	await frame(1)
	expect(land.sampled_from==s.wind_after,"resample lee at wind shift")
	expect(land.tree_push.dot(-wf)>0,"inertia through wind shift")
	await frame(45)
	expect(land.tree_push.normalized().dot(-s.wind_after)>0.95,"settle into new wind direction")
	print("WIND gpu_ms=",gpu/(150 if film else 60)," push=",land.tree_push," checks=",checks," failures=",errors)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if errors else 0)
