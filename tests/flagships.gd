extends "res://tests/hunts.gd"

# Compare always chasing the core with following the attack guides.
func respond(game,tick):
	var a = game.fleet.counter
	var p = game.pilot
	if a.kind==0 and a.radius()<p.distance_to(a.origin)+52:
		return a.origin+Vector2.from_angle(a.heading)*495
	if a.kind==1:
		var d = a.vents[0]
		var offset = Vector2(180 if d.x<720 else -180,0)
		return d+offset if a.t<.74 else d
	if a.kind==2:
		var target = Vector2(720,590)
		var best = INF
		for i in a.RAYS:
			var q = a.origin+a.axis(i).rotated(PI/6)*328
			if q.y>245 and q.x>86 and q.x<1354:
				var rating = q.distance_to(p)
				if rating<best:
					target = q
					best = rating
		return target
	return Vector2(a.host.pos.x+cos(a.host.age*(.68+game.sector*.13))*61,602+sin(game.elapsed*1.8)*57)

func run():
	var args = OS.get_cmdline_user_args()
	var level = int(args[0]) if args else 2
	var rank = int(args[1]) if args.size()>1 else 0
	var style = int(args[2]) if args.size()>2 else 1
	var game = Pilot.new()
	game.save_path = "user://flagships-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = level
	for sector in 3:
		for follow in [false,true]:
			prepare(game,style)
			game.sector = sector
			game.hits = 0
			game.incoming = 0
			game.command.pending = rank
			game.launch()
			game.start_wave(game.Routes.BOSS_WAVE)
			game.low = game.hull
			var a = game.fleet.counter
			for tick in 60*180:
				if not game.flying:
					break
				if not game.fleet.ending and tick%5==0:
					if follow and a.kind>=0:
						game.point_ship(respond(game,tick))
					else:
						var h = a.host
						game.point_ship(Vector2(h.pos.x+cos(h.age*(.68+sector*.13))*61,602+sin(game.elapsed*1.8)*57))
					if game.shield<24:
						game.support.command(game,1)
					if game.charged.reserve>=3 and a.kind<0:
						game.charged.requested = true
				game.step(1.0/60)
			print("%s / %s / %s / %.1fs / dodged %d of %d / hits %d / damage %d / low %d / boss %d"%[game.Routes.BOSSES[sector],"evade" if follow else "chase",game.outcome,game.elapsed,a.dodged,a.attacks,game.hits,game.incoming,game.low,a.host.hp])
			if game.flying:
				game.finish(false)
	game.stop_audio()
	quit()
