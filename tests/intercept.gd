extends "res://tests/balance.gd"

func run():
	var args = OS.get_cmdline_user_args()
	var diff = int(args[0]) if args else 1
	var game = Pilot.new()
	game.save_path = "user://intercept-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = diff
	for i in 3:
		for priority in [false,true]:
			seed(185)
			game.gear = game.Gear.new()
			game.gear.initial()
			game.sector = i
			game.hits = 0
			game.incoming = 0.0
			game.launch()
			game.low = game.hull
			for tick in 60*420:
				if not game.flying:
					break
				if not game.fleet.ending:
					aim(game,tick,i)
					if priority and tick%5==0:
						for e in game.enemies:
							if e.kind=="specialist" and e.pos.y<520 and e.phase!="exit":
								game.point_ship(Vector2(e.pos.x,694))
								if e.phase=="lock":
									game.support.command(game,0)
									game.charged.requested = true
				game.step(1.0/60)
			var b = game.specialists
			print("%s sector %d priority %s / %s %.1fs, %d hits, low %.1f, specialists %d/%d, interrupted %d, fled %d"%[game.Challenge.NAMES[diff],i+1,priority,game.outcome,game.elapsed,game.hits,game.low,b.wins,b.sent,b.breaks,b.routed])
	game.stop_audio()
	quit()
