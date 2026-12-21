extends "res://tests/run.gd"

func capture(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func test_all():
	seed(912)
	game = Game.new()
	game.save_path = "user://officers-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.front.open(game.Frontend.Page.ROUTES)
	game.front.entered = 1
	await capture("mission23")
	for i in 5:
		press(KEY_G)
	await capture("ranks")
	press(KEY_I)
	await capture("ranks-bay")
	press(KEY_ENTER)
	var battle = game.command
	game.auto_fire = false
	game.gear.supports.fill(null)
	game.gear.equipped[1] = null
	game.refresh()
	for n in 3:
		game.sector = n
		game.command.pending = 5
		game.launch()
		for i in 760:
			game.hull = game.stats[5]
			game.step(1.0/60)
			if n==0 and i==582 or n==1 and i==548 or n==2 and i==719:
				await capture("captain-%d"%n)
		game.finish(false)
	for i in 3:
		game.gear.put(game.gear.destination(game.gear.Signature.weapon(game.gear,i,5)),game.gear.Signature.weapon(game.gear,i,5))
	game.refresh()
	game.selected = 32
	press(KEY_ENTER)
	game.front.hide()
	await capture("trophies23")
	DirAccess.remove_absolute(game.save_path)
	game.stop_audio()
	quit()
