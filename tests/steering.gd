extends "res://tests/balance.gd"

# Follow a target every 1/6 s, dodging telegraphed vertical beams. Leave the
# trigger on auto. The second run additionally uses pulse and the repair wing.
func run():
	var args = OS.get_cmdline_user_args()
	var mode = int(args[0]) if args else 1
	var game = Pilot.new()
	game.save_path = "user://steering-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = mode
	var zones = [int(args[1])-1] if args.size()>1 else [0,1,2]
	for z in zones:
		for use_commands in 2:
			seed(int(args[2]) if args.size()>2 else 185)
			game.sector = z
			game.gear = game.Gear.new()
			game.gear.initial()
			game.hits = 0
			game.incoming = 0
			game.launch()
			game.low = game.hull
			for tick in 60*390:
				if not game.flying:
					break
				if tick%10==0 and not game.fleet.ending:
					var e = game.nearest(game.pilot)
					if e:
						var x = e.pos.x
						for beam in game.beams:
							if absf(x-beam.x)<76:
								x += -112 if x>720 else 112
						game.point_ship(Vector2(x,695))
				if use_commands:
					if game.shield<20:
						game.support.command(game,1)
					if game.shots.filter(func(b): return b.bad).size()>=8:
						game.pulse()
				game.step(1.0/60)
			print("Route %d   %s   %s   wave %d after %ds   hits %d   incoming %d   hull %d   stops %d"%[z+1,"Commands" if use_commands else "Mouse",game.outcome,game.wave,game.elapsed,game.hits,game.incoming,maxi(0,roundi(game.low)),game.squadrons.stopped])
	quit()
