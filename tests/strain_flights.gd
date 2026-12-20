extends "res://tests/balance.gd"

# Same level, airframe, affix rolls and support loadout. The only deliberate
# change between flights is the strain on the living equipment.
func run():
	var args = OS.get_cmdline_user_args()
	var sector_run = args.size()>1
	var game = Pilot.new()
	game.save_path = "user://strains-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = int(args[0]) if args else 2
	for style in 4:
		seed(328)
		game.gear = game.Gear.new()
		game.gear.initial()
		for i in 11:
			var address = game.yard.PORTS[i]
			var kind = game.gear.mount_type(address)
			var item = game.gear.graft(kind)
			item.level = 5
			var strain = style if style<3 else [1,1,1,0,2,2,0,0,2,0,0][i]
			game.strains.change(item,strain)
			game.gear.put(address,item)
		game.sector = 2
		game.launch()
		if not sector_run:
			game.start_wave(7)
		game.hits = 0
		game.low = game.hull
		var boss = game.enemies[0] if not sector_run else null
		var initial = game.stats.duplicate()
		for frame in 60*(390 if sector_run else 115):
			if not game.flying:
				break
			if not game.fleet.ending and frame%5==0:
				if boss:
					var x = boss.pos.x+cos(boss.age*.94)*60
					game.point_ship(Vector2(x,630))
				else:
					aim(game,frame,game.sector)
				if game.dash<=0 and frame>60:
					game.steer(0.001,Vector2.ZERO,true)
				if game.charged.reserve>=2:
					game.charged.requested = true
			game.step(1.0/60)
		print("%s / gun %d, fire %+d%%, hull %d, shield %d / %s in %.1fs / hits %d, lowest hull %d / boss %d"%[
			["Native","Feral","Tidal","Mixed"][style],initial[0],initial[3],initial[5],initial[4],game.outcome,game.elapsed,game.hits,game.low,boss.hp if boss else 0])
		if game.flying:
			game.finish(false)
	game.stop_audio()
	quit()
