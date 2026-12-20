extends "res://tests/hunts.gd"

class Metered extends Pilot:
	var interval = 0.0
	var barrier = 0.0
	var plating = 0.0
	var gate = 0.0
	var grouped = 0
	func recover_kill():
		if elapsed<gate:
			grouped += 1
			return
		var s = shield
		var h = hull
		super.recover_kill()
		if shield>s or hull>h:
			gate = elapsed+interval
		barrier += shield-s
		plating += hull-h

func run():
	var args = OS.get_cmdline_user_args()
	var game = Metered.new()
	game.save_path = "user://pressure-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.front.hide()
	game.muted = true
	var difficulty = int(args[0]) if args else 1
	var style = int(args[1]) if args.size()>1 else 0
	var sector = int(args[2]) if args.size()>2 else 0
	game.options.values.difficulty = difficulty
	var recovery_test = args.size()>3 and args[3]=="reactor"
	for variant in ([0.0,1.5,99.0] if recovery_test else [0,1]):
		prepare(game,style)
		if not style:
			game.gear = game.Gear.new()
			seed(185)
			game.gear.initial()
			# Fit just the free legendary reactor from the starting bay.
			game.gear.move_item(3,35)
		game.sector = sector
		game.hits = 0
		game.incoming = 0
		game.interval = variant if recovery_test else 0.0
		game.barrier = 0
		game.plating = 0
		game.grouped = 0
		game.gate = 0
		game.launch()
		if recovery_test:
			game.fractures.active = false
		game.low = game.hull
		for tick in 60*396:
			if not game.flying:
				break
			if not game.fleet.ending:
				aim(game,tick,sector)
				if not recovery_test and variant and game.fractures.pieces and tick%5==0:
					game.point_ship(game.fractures.pieces.front().landing)
			game.step(1.0/60)
		print("%s / preset %d / sector %d / %s %.1f / %s  %.1fs  hits %d  incoming %d  low %d   hull loss %d   kills %d   caught %d of %d   quick kills %d   shield +%d   hull +%d"%[
			game.Challenge.NAMES[difficulty],style,sector,"gap" if recovery_test else "retrieve",variant,game.outcome,game.elapsed,game.hits,game.incoming,game.low,game.recorder.session.hull,game.kills,game.fractures.caught,game.fractures.sent,game.grouped,game.barrier,game.plating])
	game.stop_audio()
	DirAccess.remove_absolute(game.save_path)
	DirAccess.remove_absolute(game.options.path)
	quit()
