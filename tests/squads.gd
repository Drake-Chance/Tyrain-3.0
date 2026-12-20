extends "res://tests/balance.gd"

func run():
	var args = OS.get_cmdline_user_args()
	var mode = int(args[0]) if args else 1
	var game = Pilot.new()
	game.save_path = "user://squads-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	var squads = game.squadrons
	for style in 2:
		for z in 3:
			for strategy in 2:
				seed(185)
				game.gear = game.Gear.new()
				game.gear.initial()
				if style:
					game.gear.move_item(0,32)
					for item in game.gear.equipped+game.gear.supports:
						item.level = 6
				game.sector = z
				game.options.values.difficulty = mode
				game.launch()
				game.hits = 0
				game.incoming = 0
				game.low = game.hull
				for tick in 60*16:
					if not game.flying:
						break
					var leader = squads.leader
					if strategy and leader and not squads.fired:
						if tick%4==0:
							game.point_ship(Vector2(squads.station(2).x,610))
						if game.charged.reserve>=1 and absf(leader.pos.x-game.pilot.x)<38 and leader.pos.y>112:
							game.charged.requested = true
					else:
						aim(game,tick,z)
					game.step(1.0/60)
				print("Kit %d   route %d   %s   stopped %d   volleys %d   hits %d   incoming %d   hull %d"%[style,z+1,"focus" if strategy else "plain",squads.stopped,squads.released,game.hits,game.incoming,game.low])
				game.finish(false)
	quit()
