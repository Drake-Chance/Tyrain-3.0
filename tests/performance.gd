extends SceneTree
var start = Time.get_ticks_msec()
var baseline = start

func read(label):
	var now = Time.get_ticks_msec()
	var resource = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	var cpu = Performance.get_monitor(Performance.MEMORY_STATIC)/1048576
	var tex = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576
	var gpu = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576
	print("%s elapsed %d ms diff %d ms res %d CPU %0.1f MiB GPU %0.1f MiB texture %0.1f MiB"%[label,now-start,now-baseline,resource,cpu,gpu,tex])
	baseline = now

func _initialize():
	run.call_deferred()

func run():
	if DisplayServer.get_name()=="headless":
		printerr("Use a display to include draw timings.")
		quit(1)
		return
	seed(634)

	read("start")
	var Game = load("res://main.gd")
	read("script")
	var game = Game.new()
	game.save_path = "user://measure-%d.json"%Time.get_ticks_usec()
	read("new")
	root.add_child(game)
	game.set_physics_process(false)
	read("ready")
	await RenderingServer.frame_post_draw
	read("first draw")
	for n in 30:
		await RenderingServer.frame_post_draw
	read("30 title frames")
	game.front.hide()
	game.launch()
	read("launch")
	var times = []
	var previous = Time.get_ticks_usec()
	for n in 180:
		game.step(1.0/60)
		await RenderingServer.frame_post_draw
		var now = Time.get_ticks_usec()
		times.append((now-previous)/1000.0)
		previous = now
		if n==34:
			read("35 play frames")
		if n==0:
			read("first play frame")
	read("180 play frames")
	times.sort()
	print("Play frame ms   median %.2f   p95 %.2f   max %.2f"%[times[89], times[170], times[-1]])
	var textures = game.Textures
	var passed = textures.cache.size()<=textures.LIMIT
	print("Cached art ",textures.cache.size()," / ",textures.LIMIT)
	for path in textures.cache:
		if not textures.cache[path] is Texture2D:
			passed = false
			push_error("Failed to load "+path)
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.25).timeout
	quit(0 if passed else 1)
