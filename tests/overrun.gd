extends "res://tests/hunts.gd"

var shelter = 0.0
var hold_for = 0.0

func counter(game,tick,park):
	if park:
		return
	if tick%6==0:
		var target = game.nearest(Vector2(game.pilot.x,483))
		var battle = game.command
		if battle.leader:
			target = battle.leader
			if battle.satellites and (battle.pattern!=1 or battle.satellites[0].pos.y<515):
				target = battle.satellites[0]
		var px = target.pos.x if target else 720
		if target and target.boss:
			px += cos(target.age*(.68+game.sector*.13))*117
		px += 63*sin(game.elapsed*3.2)
		var py = 656+121*sin(game.elapsed*2.1)
		for beam in game.beams:
			if absf(px-beam.x)<96:
				px += -113 if px>720 else 113
		if battle.leader and battle.pattern==1:
			for pod in battle.satellites:
				if pod.cd<.65 and pod.target.distance_to(Vector2(px,py))<184:
					py = pod.target.y+194 if pod.target.y<575 else pod.target.y-194
		if not "ignore" in OS.get_cmdline_user_args() and battle.flanks and battle.barrage<.75:
			var best = -INF
			var goal = py
			for row in range(355,802,45):
				var gap = 500
				for lane in battle.flanks:
					gap = minf(gap,absf(row-lane.y))
				var merit = minf(129,gap)-.22*absf(row-game.pilot.y)+row*.04
				if merit>best:
					goal = row
					best = merit
			py = goal
			shelter = py
			hold_for = game.elapsed+1.48
		elif hold_for>game.elapsed:
			py = shelter
		if battle.linked and game.dash<=0:
			game.steer(.016,Vector2.DOWN,true)
		if game.tide.active:
			px = game.tide.walls.center(game.tide.t)
		game.point_ship(Vector2(px,py))
	if game.shots.filter(func(b): return b.bad).size()>=11:
		game.pulse()
	if game.shield<24:
		game.support.command(game,1)
	if game.support.charge[0]>=1 and game.enemies:
		game.support.command(game,0)
	if game.special.kind>=0 and game.enemies and game.special.cooldown<=0:
		game.special.activate(game)

func run():
	var args = OS.get_cmdline_user_args()
	var difficulty = int(args[0]) if args else 1
	var style = int(args[1]) if args.size()>1 else 1
	var rank = int(args[2]) if args.size()>2 else 1
	var sector = int(args[3]) if args.size()>3 else 0
	var game = Pilot.new()
	game.save_path = "user://overrun-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.options.values.difficulty = difficulty
	prepare(game,1 if style>=5 else style)
	# Compare identical epic rolls with or without combat traits.
	if style in [6,7]:
		for i in 8:
			var item = game.gear.equipped[i]
			item.tier = 2
			item.base = roundi(item.base*1.32/1.48)
			if style==7:
				item.affix = i
	if style==5:
		var gear = game.gear
		gear.scrap = 4100
		gear.spores = 66
		gear.core = 2
		gear.cores[2] = true
		gear.equipped[5] = gear.relic(3)
		gear.equipped[1] = gear.Signature.weapon(gear,1,5)
		gear.supports[1] = gear.Signature.weapon(gear,0,5)
		for address in gear.builds.MOUNTS:
			var item = gear.at(address)
			item.level = 10
			var stat = 1 if item.slot!=1 else 4
			var source = stat if item.mods.has(str(stat)) else gear.Tune.sources(item).front()
			gear.Tune.install(gear,item,source,stat,3)
	game.sector = sector
	game.command.pending = rank
	game.launch()
	game.low = game.hull
	for tick in 60*420:
		if not game.flying:
			break
		if not game.fleet.ending:
			counter(game,tick,"park" in args)
		game.step(1.0/60)
	print("%s / style %d / rank %d sector %d / %s / %.1fs / hits %d / low %d / kills %d / commanders %d, %d escaped"%[game.Challenge.NAMES[difficulty],style,rank,sector,game.outcome,game.elapsed,game.hits,game.low,game.kills,game.command.defeated,game.command.escaped])
	game.stop_audio()
	quit(int(game.flying))
