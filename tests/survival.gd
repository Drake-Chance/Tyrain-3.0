extends "res://tests/hunts.gd"

func fly(game,tick,stationary):
	var hive = game.hive
	if hive.choice:
		# Prefer survival when hurt, otherwise build around the main gun.
		var priority = [3,7,4,0,2,1,5,6] if game.hull<game.stats[5]*.7 else [0,7,4,2,1,3,5,6]
		var slot = hive.chamber*2
		hive.selected = int(priority.find(hive.deck[slot])>priority.find(hive.deck[slot+1]))
		hive.choose(game)
		hive.choose(game)
	if stationary:
		return
	if tick%5==0:
		var target = game.nearest(Vector2(game.pilot.x,530))
		if hive.eyes:
			target = hive.eyes.front()
		elif hive.heart:
			target = hive.heart
		var x = target.pos.x if target else 720
		var y = 655+130*sin(game.elapsed*3.6)
		if hive.heart:
			x += cos(hive.heart.age*(.54 if hive.eyes else .83))*(66 if hive.eyes else 85)
		x += 47*sin(game.elapsed*3.45)
		for pool in hive.pools:
			if pool.time<=.64 and Vector2(x,y).distance_to(pool.p)<pool.radius+55:
				y = pool.p.y-198 if pool.p.y>575 else pool.p.y+198
		for beam in game.beams:
			if absf(x-beam.x)<72:
				x += -93 if x>720 else 93
		game.point_ship(Vector2(x,y))
	if game.shots.filter(func(b): return b.bad).size()>=13:
		game.pulse()
	if game.shield<36:
		game.support.command(game,1)
	if game.support.charge[0]>=1 and game.enemies:
		game.support.command(game,0)
	if game.enemies and game.special.kind>=0 and game.special.cooldown<=0:
		game.special.activate(game)

func run():
	var args = OS.get_cmdline_user_args()
	var difficulty = int(args[0]) if args else 1
	var style = int(args[1]) if args.size()>1 else 1
	var game = Pilot.new()
	game.save_path = "user://survival-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = difficulty
	prepare(game,style)
	game.hive.pending = true
	game.launch()
	game.low = game.hull
	var times = []
	for tick in 60*340:
		if not game.flying:
			break
		if not game.fleet.ending:
			fly(game,tick,"park" in args)
		game.step(1.0/60)
		if game.hive.cleared>times.size():
			times.append([roundi(game.hull),game.hits])
	print("%s / preset %d / %s  %.1fs  hits %d  low %d   kills %d   "%[game.Challenge.NAMES[difficulty],style,game.outcome,game.elapsed,game.hits,game.low,game.kills],times," mutations ",game.hive.mutations," spores ",game.hive.pot)
	game.stop_audio()
	quit(int(game.flying))
