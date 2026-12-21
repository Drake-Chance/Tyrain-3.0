extends SceneTree

func _initialize():
	run.call_deferred()

func capture(path):
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png(path)

func run():
	seed(532)
	var game = preload("res://main.gd").new()
	game.save_path = "user://preview-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	for view in ["title","missions","manual","settings","quit"]:
		game.front.open(["title","missions","manual","settings","quit"].find(view))
		if view=="manual":
			game.front.choose(game.front.EXPLORE_TAB)
		game.front.entered = 1
		await capture("user://"+view+".png")
	game.front.open(game.Frontend.Page.GUIDEBOOK)
	game.front.entered = 1
	for i in [0,1,2]:
		game.front.choose(i)
		await capture("user://guide%d.png"%i)
	game.front.open(game.Frontend.Page.ROUTES)
	game.front.entered = 1
	game.options.values.difficulty = 2
	await capture("user://veteran.png")
	game.front.hide()
	await capture("user://hangar.png")
	game.options.values.difficulty = 1
	game.toggle_foundry()
	await capture("user://foundry.png")
	game.workshop.select(9)
	await capture("user://wings.png")
	game.workshop.select(3)
	game.drill.begin(game,3,2)
	for tick in 19:
		game.step(1.0/60)
	await capture("user://drill.png")
	game.drill.change_level(game,3)
	for tick in 21:
		game.step(1.0/60)
	await capture("user://drillmax.png")
	game.drill.stop(game)
	game.workshop.hide()
	for i in 3:
		game.sector = i
		game.launch()
		for tick in 350:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("user://sortie%d.png"%i)
		for tick in 930:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("user://ground%d.png"%i)
		game.launch()
		if i==1:
			game.fleet.encounter(game)
			game.spawn_enemy("guard",330,355)
			game.spawn_enemy("dart",415,335)
			game.spawn_enemy("bomber",800,452)
			for tick in 32:
				game.step(1.0/60)
			await capture("user://ambush.png")
			game.launch()
		game.start_wave(7)
		for tick in 244:
			game._process(1.0/60)
			game.step(1.0/60)
		await capture("user://boss%d.png"%i)
	game.strike(game.enemies.front(),999999)
	for tick in 59:
		game.step(1.0/60)
	await capture("user://wreck.png")
	for tick in 80:
		if game.flying:
			game.step(1.0/60)
	await capture("user://results.png")
	game.gear.maps = [true,true,false]
	game.open_secrets()
	game.front.entered = 1
	await capture("user://secrets.png")
	game.front.confirm_choice()
	for tick in 475:
		game._process(1.0/60)
		game.step(1.0/60)
	await capture("user://covert.png")
	for mode in [3,4,5]:
		game.gear.equipped[0] = game.gear.roll(0,2,mode)
		game.launch()
		for i in 5:
			game.spawn_enemy("heavy",720+130*(i-2),455)
		game.fire()
		for tick in 20 if mode==3 else 3:
			game.step(1.0/60)
		await capture("user://gun%d.png"%mode)
	game.launch()
	for i in 5:
		var fx = ["tracer","torpedo","shard","flak","seeker"][i]
		for j in range(-2,3):
			game.shoot(Vector2(400+i*158,100),Vector2.DOWN.rotated(j*.19)*280,7,true,false,fx)
	for tick in 52:
		game.update_shots(1.0/60)
	game.bank = 1
	await capture("user://salvo.png")
	game.bank = -1
	await capture("user://bank_left.png")
	game.finish(false)
	game.front.open(game.Frontend.Page.STORY)
	game.front.entered = 1
	game.front.selection = 0
	await capture("user://chapters.png")
	game.front.selection = 1
	await capture("user://locked.png")
	game.front.hide()
	for i in 3:
		game.sector = i
		game.pending_story = true
		game.launch()
		await capture("user://radio%d.png"%i)
		for leg in [2,4]:
			game.enemies.clear()
			game.start_wave(leg)
			game.elapsed = 68.0 if leg==2 else 174.0
			game.story.begin_operation(game)
			for tick in 900:
				game.step(1.0/60)
			await capture("user://story%d-%d.png"%[i,leg])
			game.story.marks = 99
			game.story.finish_operation(game)
		game.finish(true)
		await capture("user://ending%d.png"%i)
	game.front.open(game.Frontend.Page.STORY)
	game.front.entered = 1
	await capture("user://finale.png")
	game.front.hide()
	game.change_view()
	game.front.hide()
	game.gear = game.Gear.new()
	game.gear.initial()
	game.gear.scrap = 9200
	game.gear.reward(540)
	game.open_builds()
	for i in 11:
		game.gear.builds.install(game.gear,game.gear.builds.MOUNTS[i],1 if i<6 else 2 if i<9 else 3)
	game.refresh()
	game.loadout.select(2,1)
	game.gear.builds.assign(game.gear,0)
	await capture("user://chips.png")
	game.loadout.select(0,1)
	await capture("user://loadouts.png")
	game.loadout.hide()
	await capture("user://chip_hangar.png")
	for i in 4:
		for j in 6:
			game.gear.builds.install(game.gear,32+j,i)
		game.launch()
		for tick in 171:
			game.step(1.0/60)
		game.special.activate(game)
		for tick in 3 if i==2 else 14:
			game.step(1.0/60)
		await capture("user://special%d.png"%i)
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	await create_timer(.35).timeout
	quit()
