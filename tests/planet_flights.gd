extends "res://tests/hunts.gd"

# Isolate the final engagement at standard physics rate with the same pilot
# chasing the core either continuously or only between counterattacks.
func guidance(a,p):
	var map = a.planets
	match a.kind:
		3:
			var i = 0
			while i<2 and map.crest(i,a.t)>map.focus.y+38:
				i += 1
			return Vector2(map.gap(i),map.focus.y)
		4: return map.focus+Vector2(108*map.turn,0)
		5: return map.focus
		6: return Vector2(map.center(a.t),map.focus.y)
	return p

func run():
	var args = OS.get_cmdline_user_args()
	var level = clampi(int(args[0]),1,3) if args else 2
	var style = int(args[1]) if args.size()>1 else 1
	var game = Pilot.new()
	game.save_path = "user://planet-flights-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = level
	for i in 4:
		for scenario in 3:
			prepare(game,style)
			for k in 4:
				game.gear.records[game.Frontier.record(k)] = {"wins":1,"score":1}
			game.frontier.pending = i
			game.hits = 0
			game.incoming = 0
			game.launch()
			game.frontier.earned = scenario==2
			game.start_wave(7)
			game.low = game.hull
			var a = game.fleet.counter
			for frame in 60*180:
				if not game.flying:
					break
				if not game.fleet.ending and frame%5==0:
					var h = a.host
					var target = Vector2(h.pos.x+cos(h.age*(.68+game.sector*.13))*61,602+sin(game.elapsed*1.8)*57)
					game.point_ship(guidance(a,target) if scenario>0 else target)
					if game.shield<24:
						game.support.command(game,1)
					if game.charged.reserve>=3 and a.kind<0:
						game.charged.requested = true
				game.step(1.0/60)
			print("%s / %s / %s / %.1fs / dodged %d of %d / hits %d / damage %d / low %d / boss %d"%[game.Frontier.BOSSES[i],["chase","evade","objective"][scenario],game.outcome,game.elapsed,a.dodged,a.attacks,game.hits,game.incoming,game.low,a.host.hp])
			if game.flying:
				game.finish(false)
	game.stop_audio()
	quit()
