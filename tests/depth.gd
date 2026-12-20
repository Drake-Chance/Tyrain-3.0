extends "res://tests/hunts.gd"

func steer(game,tick):
	if tick%5==0:
		var boss = game.vault
		var target = boss.seals[0] if boss.seals else boss.core
		var x = target.pos.x+34*sin(game.elapsed*3.1)
		var y = 685+sin(game.elapsed*2.8)*76
		for vent in boss.vents:
			if vent.pos.distance_to(Vector2(x,y))<143:
				y = vent.pos.y+(149 if vent.pos.y<650 else -149)
		for beam in game.beams:
			if absf(x-beam.x)<52:
				x += -86 if x>720 else 86
		game.point_ship(Vector2(x,y))
	if game.shots.filter(func(b): return b.bad).size()>=13:
		game.pulse()
	if game.shield<26:
		game.support.command(game,1)
	if game.support.charge[0]>=1 and game.enemies:
		game.support.command(game,0)
	if game.charged.reserve>=3:
		game.charged.requested = true
	if game.special.kind>=0 and game.special.cooldown<=0:
		game.special.activate(game)

func run():
	var args = OS.get_cmdline_user_args()
	var difficulty = int(args[0]) if args else 1
	var style = int(args[1]) if args.size()>1 else 1
	var game = Pilot.new()
	game.save_path = "user://depth-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = difficulty
	var ok = true
	for route in 3:
		prepare(game,style)
		# Compare 6 Ember + 5 Bastion with the same chip counts, gun, and AI.
		if "solid" in args:
			for i in 11:
				game.gear.at(game.gear.builds.MOUNTS[i]).chip = 0 if i in [0,1,2,8,9,10] else 1
		if "breach" in args:
			for i in 11:
				game.gear.at(game.gear.builds.MOUNTS[i]).chip = 0 if i in [0,2,3,4,5,6] else 1
		if "empty" in args:
			for part in game.gear.equipped+game.gear.supports:
				part.erase("chip")
		game.gear.maps[route] = true
		game.gear.vaults[route] = true
		game.vault.pending = route
		game.hits = 0
		game.incoming = 0
		game.launch()
		game.low = game.hull
		var times = []
		for tick in 60*94:
			if not game.flying:
				break
			steer(game,tick)
			game.step(1.0/60)
			if game.vault.broken>times.size():
				times.append(roundi(game.elapsed))
		ok = ok and not game.flying
		print("%s / preset %d / %s / %s  %.1fs  hits %d  incoming %d  low %d   hp %d  "%[game.Challenge.NAMES[difficulty],style,game.Vault.NAMES[route],game.outcome,game.elapsed,game.hits,game.incoming,game.low,game.vault.core.hp],times,"   links ",game.reactions.counts)
	game.stop_audio()
	quit(0 if ok else 1)
