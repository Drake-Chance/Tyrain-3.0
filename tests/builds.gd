extends "res://tests/balance.gd"

# Compare a fixed Kestrel, level and seed. Keep every weapon and pilot action
# the same while replacing only the six systems between targeting and salvage.
const Yard = preload("res://ui/shipyard.gd")

func run():
	var args = OS.get_cmdline_user_args()
	var difficulty = clampi(int(args[0]),0,3) if args else 2
	var level = clampi(int(args[1]),1,10) if args.size()>1 else 4
	var game = Pilot.new()
	game.save_path = "user://systems-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	game.sector = 0
	game.options.values.difficulty = difficulty
	print("Warden    /    ",game.Challenge.NAMES[difficulty],"    /    level ",level,"    /    seed 185")
	var ok = true
	for mode in 5:
		seed(185)
		game.gear = game.Gear.new()
		game.gear.initial()
		var gear = game.gear
		for i in gear.builds.MOUNTS.size():
			var slot = gear.mount_type(gear.builds.MOUNTS[i])
			var variant = [1,0,0,0,0,0,0,0,0,1,0][i]
			if slot>=2 and slot<=7:
				variant = mode if mode<4 else [1,2,0,2,1,2][slot-2]
			var part = Yard.blueprint(slot,variant)
			part.level = level
			gear.put(gear.builds.MOUNTS[i],part)
		game.hits = 0
		game.incoming = 0.0
		game.launch()
		game.low = game.hull
		game.start_wave(7)
		seed(185)
		var title = gear.Bio.LINES[mode] if mode<4 else "Hybrid"
		for tick in 60*160:
			if not game.flying:
				break
			if not game.fleet.ending:
				aim(game,tick,0)
			game.step(1.0/60)
		ok = ok and not game.flying
		print("%8s  %s  %.1fs  hits %d  incoming %d  low %d  shield %d  stats "%[title,game.outcome,game.elapsed,game.hits,game.incoming,game.low,game.shield],game.stats)
	game.stop_audio()
	quit(0 if ok else 1)
