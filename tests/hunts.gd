extends "res://tests/balance.gd"

func prepare(game,style):
	seed(185)
	game.gear = game.Gear.new()
	var gear = game.gear
	gear.initial()
	for i in 11:
		var address = gear.builds.MOUNTS[i]
		var slot = gear.mount_type(address)
		var item = gear.at(address)
		if style==3:
			gear.airframe = 2
			item = gear.roll(slot,3,[3,2,2,1,1,1,1,2,0,0,2][i])
		elif style==4:
			gear.airframe = 1
			item = gear.roll(slot,3,[4,0,1,2,2,2,2,2,2,1,0][i])
		elif style==1:
			item = gear.roll(slot,3,[1,1,1,1,1,1,2,2,0,1,0][i])
		elif style==2:
			item = gear.graft(slot)
		item.level = 10
		if style>0:
			item.chip = (2 if style==4 else 0) if i<6 else 1
		gear.put(address,item)

func steer(game,tick):
	if tick%6==0:
		var target = game.nearest(Vector2(game.pilot.x,500))
		var x = target.pos.x if target else 720
		for part in game.siege.parts:
			if part.pos.y>82 and part.hp>0:
				x = part.pos.x
				break
		x += 54*sin(game.elapsed*3.1)
		for beam in game.beams:
			if absf(x-beam.x)<80:
				x += -111 if x>720 else 111
		var sweep = game.siege.sweep
		var y = 680+sin(game.elapsed*2.8)*94
		if sweep.active and not sweep.spent and sweep.warning<.6 and OS.get_cmdline_user_args().size()<3:
			x = sweep.closest(Vector2(game.pilot.x,y))
		game.point_ship(Vector2(x,y))
	if game.shots.filter(func(b): return b.bad).size()>=14:
		game.pulse()
	if game.shield<26:
		game.support.command(game,1)
	if game.support.charge[0]>=1 and game.enemies:
		game.support.command(game,0)
	if game.siege.parts and game.siege.parts[0].pos.y>80 and game.special.kind>=0 and game.special.cooldown<=0:
		game.special.activate(game)

func run():
	var args = OS.get_cmdline_user_args()
	var difficulty = int(args[0]) if args else 1
	var style = int(args[1]) if args.size()>1 else 1
	var game = Pilot.new()
	game.save_path = "user://hunt-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = difficulty
	var ok = true
	for route in 3:
		prepare(game,style)
		game.siege.pending = route
		game.hits = 0
		game.incoming = 0
		game.launch()
		game.low = game.hull
		var times = []
		for tick in 60*219:
			if not game.flying:
				break
			if not game.fleet.ending:
				steer(game,tick)
			game.step(1.0/60)
			if game.siege.destroyed.size()>times.size():
				times.append(roundi(game.elapsed))
		ok = ok and not game.flying
		print("%s / preset %d / %s / %s  %.1fs  hits %d  incoming %d  low %d   kills %d   "%[game.Challenge.NAMES[difficulty],style,game.Siege.NAMES[route],game.outcome,game.elapsed,game.hits,game.incoming,game.low,game.kills],times," sweep hits ",game.siege.sweep.hits," passes ",game.siege.sweep.passes)
	game.stop_audio()
	quit(0 if ok else 1)
