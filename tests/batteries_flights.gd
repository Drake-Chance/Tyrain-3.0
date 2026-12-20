extends "res://tests/hunts.gd"

func run():
	var args = OS.get_cmdline_user_args()
	var game = Pilot.new()
	game.save_path = "user://batteries-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = int(args[0]) if args else 2
	var fx = game.field.battery
	for zone in [0,1,2,3]:
		for respond in [false,true]:
			prepare(game,2)
			game.sector = zone%3
			if zone==3:
				game.frontier.pending = 0
			game.hits = 0
			game.launch()
			game.low = game.hull
			for tick in 60*355:
				if not game.flying:
					break
				if not game.fleet.ending:
					aim(game,tick,game.sector)
					if respond and tick%5==0:
						if fx.shells and fx.shells.front().age>=0:
							var safe = fx.shells.front().pos
							safe.y += -174 if safe.y>=460 else 174
							game.point_ship(safe)
						elif fx.shells:
							game.point_ship(Vector2(fx.shells.front().gun.pos.x,690))
				game.step(1.0/60)
			print("%d / zone %d / counter %d / %s   %.1fs   fired %d   disabled %d   intercepted %d   hit %d   lured %d   hull loss %d"%[game.difficulty,zone,int(respond),game.outcome,game.elapsed,fx.launched,fx.broken,fx.caught,fx.hits,fx.lured,game.recorder.session.hull])
	game.stop_audio()
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	quit()
