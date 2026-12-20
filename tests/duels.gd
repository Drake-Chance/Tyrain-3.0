extends "res://tests/balance.gd"

# Each pair uses the same pilot and seed. Only the target changes.
func run():
	var args = OS.get_cmdline_user_args()
	var difficulty = int(args[0]) if args else 1
	var level = int(args[1]) if args.size()>1 else 1
	var game = Pilot.new()
	game.save_path = "user://duel-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = difficulty
	for id in 6:
		for aim_port in [false,true]:
			seed(185)
			game.gear = game.Gear.new()
			game.gear.initial()
			for part in game.gear.equipped+game.gear.supports:
				part.level = level
			game.refresh()
			game.sector = id/2
			game.hits = 0
			game.incoming = 0
			game.drill.begin(game,0,0,0,[],id)
			game.low = game.hull
			for i in 1600:
				var rival = game.rivals.active
				if i%5==0 and rival:
					var target = game.rivals.point(rival) if aim_port else rival.pos
					var x = target.x
					for beam in game.beams:
						if absf(x-beam.x)<75:
							x += -84 if x>720 else 84
					game.point_ship(Vector2(x,665+91*sin(i*.042)))
				game.step(1.0/60)
				if game.drill.result:
					break
			print("%s   %s   %s   %s   %.1fs   port hits %d   damage %d   incoming %d"%[game.Challenge.NAMES[difficulty],game.Rivals.PILOTS[id],"port" if aim_port else "body",game.drill.result,game.elapsed,game.rivals.weak_hits,game.drill.damage,game.incoming])
			game.drill.stop(game)
			game.loadout.hide()
	game.stop_audio()
	quit()
