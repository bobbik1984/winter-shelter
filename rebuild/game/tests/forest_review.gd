extends SceneTree
## [TUNE] Fixed camera and light. Run twice at the same viewport to compare.
const Sim=preload("res://episode.gd")
var game
var valley
var failed:=false

func _initialize():
	review.call_deferred()

func view(tag:String,p:Vector2,angle:float,distance:float,minute:int):
	game.s.pos=p
	game.s.minute=minute
	valley.yaw=deg_to_rad(angle)
	valley.zoom=distance
	game.hud.visible=tag=="start"
	game.hud.queue_redraw()
	for i in 20:
		valley.update(game.s,1.0/60,Vector2.ZERO,"")
		await process_frame
	var rid:=root.get_viewport_rid()
	var start:=Time.get_ticks_usec()
	var gpu:=0.0
	for i in 60:
		valley.update(game.s,1.0/60,Vector2.ZERO,"")
		await process_frame
		await RenderingServer.frame_post_draw
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var seconds:float=(Time.get_ticks_usec()-start)*0.000001
	print("GROVE ",tag," fps=",snappedf(60.0/seconds,0.1)," gpu_ms=",snappedf(gpu/60,0.01)," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," prim=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../"+tag+".png"))!=OK: failed=true

func expect(ok:bool,what:String):
	if not ok:
		failed=true
		push_error(what)

func check_variants():
	var land=valley.land
	var bounds:Vector2=Sim.cfg.tree_detail_range
	expect(bounds.y>bounds.x,"The near and far thresholds must be distinct")
	var sample:=MeshInstance3D.new()
	var mid:=pow((bounds.x+bounds.y)/2,2)
	expect(land.detailed.size()==3,"Outer spruce variants missing")
	for coarse in land.detailed:
		sample.mesh=coarse
		land.detail_at(sample,mid)
		expect(sample.mesh==coarse,"Early change approaching forest")
		land.detail_at(sample,0.0)
		expect(sample.mesh==land.detailed[coarse],"No close branches")
		land.detail_at(sample,mid)
		expect(sample.mesh!=coarse,"Detail lost within transition band")
		land.detail_at(sample,bounds.y*bounds.y+1)
		expect(sample.mesh==coarse,"Detail did not retire after walking away")
	sample.free()
	var batches:=0
	var rocks:=0
	for child in valley.get_children():
		if child is MultiMeshInstance3D and child.material_override==land.crag_mat:
			batches+=1
			rocks+=child.multimesh.instance_count
			expect(land.summit(child.multimesh.mesh).size()>=4,"Missing summit fan")
	expect(batches==3 and rocks==Sim.cfg.rocks.size()*8,"Rock batching changed")
	print("FOREST variants=",land.detailed.size()," crag_batches=",batches," instances=",rocks," failed=",failed)

func review():
	game=load("res://camp.tscn").instantiate()
	game.record_file="user://ridge-grove-review.cfg"
	game.offer_lesson=false
	game.shuffle_forest=false
	root.add_child(game)
	game.set_process(false)
	valley=game.valley
	check_variants()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await view("start",Sim.cfg.spawn,Sim.cfg.field_yaw_deg,Sim.cfg.field_distance,Sim.cfg.start)
	await view("stone",Vector2(0,-1.1),-15,10.8,800)
	await view("spruce",Vector2(-5.7,-1.9),39,13.2,840)
	await view("slope",Vector2(5.8,-3.9),-24,15.6,955)
	await view("ridge",Vector2(-14.5,1.8),-118,19.8,885)
	game.sounds.silence(true)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	quit(1 if failed else 0)
