extends "res://tests/hunts.gd"

func run():
	var args = OS.get_cmdline_user_args()
	var game = Pilot.new()
	game.save_path = "user://gauntlet-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	var trial = game.gauntlet
	var difficulty = int(args[0]) if args else 2
	game.options.values.difficulty = difficulty
	for style in ([int(args[1])] if args.size()>1 else [1,2]):
		for risk in [0,1]:
			prepare(game,style)
			trial.pending = true
			game.hits = 0
			game.incoming = 0
			game.launch()
			game.low = game.hull
			var times = []
			for tick in 60*550:
				if not game.flying:
					break
				if trial.choice:
					times.append(roundi(game.leg_time))
					trial.selection = risk
					trial.accept(game)
				if not game.fleet.ending:
					steer(game,tick)
					if game.dash<=0 and game.leg_time>1.1:
						game.steer(.001,Vector2.ZERO,true)
					if game.charged.reserve>=2:
						game.charged.requested = true
				game.step(1.0/60)
			times.append(roundi(game.leg_time))
			print("%s / preset %d / %d risks / %s  %.1fs  hits %d  incoming %d  low %d   down %d   "%[game.Challenge.NAMES[difficulty],style,trial.risks,game.outcome,game.elapsed,game.hits,game.incoming,game.low,trial.cleared],times)
	game.stop_audio()
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	quit()
