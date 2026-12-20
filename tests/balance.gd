extends SceneTree

# Compare the same starter equipment, wave schedule and seed with and without
# steering. Runs at normal physics resolution. Only disk writes are suppressed.
class Pilot extends "res://main.gd":
	var hits = 0
	var incoming = 0.0
	var low = 0.0
	func persist():
		save_due = -1.0
		save_count += 1
	func damage(amount,normal=Vector2.UP):
		if immune<=0:
			hits += 1
			incoming += amount*Challenge.DAMAGE[difficulty]
		super.damage(amount,normal)
		low = minf(low,hull)

func _initialize():
	run.call_deferred()

func aim(game,tick,sector):
	if tick%5==0:
		var target = game.nearest(Vector2(game.pilot.x,560))
		if target:
			var x = target.pos.x
			if target.elite:
				x += cos(target.age*(.68+sector*.13))*120
			for beam in game.beams:
				if absf(x-beam.x)<75:
					x += -105 if x>720 else 105
			game.point_ship(Vector2(x,650+sin(game.elapsed*2.3)*105))
	if game.shots.filter(func(b): return b.bad).size()>=8:
		game.pulse()
	if game.shield<20:
		game.support.command(game,1)

func run():
	var args = OS.get_cmdline_user_args()
	var sector = clampi(int(args[0])-1,0,2) if args.size()>0 else 0
	var compare_ships = args.size()>1 and args[1]=="ships"
	var game = Pilot.new()
	game.save_path = "user://balance-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.sector = sector
	var complete = true
	print("Sector ",sector+1," / starter equipment / auto-fire / seed 185")
	for scenario in (4 if compare_ships else 2):
		var moving = compare_ships or scenario==1
		var airframe = scenario if compare_ships else 0
		print(game.Hull.NAMES[airframe])
		for mode in 4:
			seed(185)
			game.gear = game.Gear.new()
			game.gear.initial()
			game.gear.airframe = airframe
			game.options.values.difficulty = mode
			game.hits = 0
			game.incoming = 0.0
			game.launch()
			game.low = game.hull
			var boss_time = 0
			for tick in 60*420:
				if not game.flying:
					break
				if moving and not game.fleet.ending:
					aim(game,tick,sector)
				game.step(1.0/60)
				if game.wave==7 and boss_time==0:
					boss_time = int(game.elapsed)
			print("%9s   %8s   %s at %ds   wave %d   kills %d   hits %d   damage %d   lowest hull %d   boss time %ds"%[
				"steered" if moving else "parked",game.Challenge.NAMES[mode],game.outcome,int(game.elapsed),game.wave,
				game.kills,game.hits,roundi(game.incoming),maxi(0,roundi(game.low)),int(game.elapsed)-boss_time if boss_time else 0])
			complete = complete and not game.flying
	quit(0 if complete else 1)
