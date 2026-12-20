extends "res://tests/hunts.gd"

# Fly along the two paths through a freighter, with the normal wave and escorts
# still running. Use the actual auto-fire, health, collision and steering code.
func run():
	var args = OS.get_cmdline_user_args()
	var level = int(args[0]) if args else 1
	var rank = int(args[1]) if args.size()>1 else 0
	var game = Pilot.new()
	game.save_path = "user://intercept-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = level
	var d = game.field.dread
	for style in range(-1,5):
		for side in 2:
			for sector in 3:
				prepare(game,maxi(0,style))
				if style<0:
					game.gear = game.Gear.new()
					game.gear.initial()
				seed(185)
				game.sector = sector
				game.command.pending = rank
				game.launch()
				game.start_wave(3)
				game.elapsed = d.START-2.0
				game.hits = 0
				game.low = game.hull
				var t = []
				var last = -1
				for tick in 60*31:
					if not game.flying or d.prize:
						break
					if not d.active or d.time<4:
						aim(game,tick,sector)
					else:
						var i = side if d.side<0 else 4 if not d.guards else 3 if d.sites[3].hp>0 else 2
						if last!=i:
							t.append([i,snappedf(d.time,.1)])
							last = i
						if tick%6==0:
							game.point_ship(Vector2(d.sites[i].pos.x,752+30*sin(d.time*3)))
						if game.shots.filter(func(b):return b.bad).size()>11:
							game.pulse()
						if game.shield<25:
							game.support.command(game,1)
					game.step(1.0/60)
				print("Kit %d / bay %d / sector %d / %s at %.1f / shots %d hits %d hull %d / %s"%[style,side,sector,"won" if d.prize and d.side==side else "wrong" if d.side>=0 and d.side!=side else "lost",d.time,d.shots,game.hits,game.low,t])
				game.finish(false)
	quit()
