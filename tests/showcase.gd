extends "res://tests/hunts.gd"

# Scripted selections and inputs for a short capture reel. Each shot starts
# at the requested encounter, then runs the game at 60 physics ticks/s.
var game

func outfitting():
	game.front.hide()
	game.flying = false
	game.dock = true
	game.selected = 32
	game.controls.keyboard_focus = true
	game.yard.open()
	game.yard.inspection.toggle(game.yard)

func flight(zone,style,planet=-1):
	if game.yard.visible:
		game.yard.inspection.toggle(game.yard)
		game.yard.leave()
	prepare(game,style)
	if planet>=0:
		for i in 4:
			game.gear.records[game.Frontier.record(i)] = {"score":1,"wins":1}
		game.frontier.pending = planet
	game.sector = zone
	game.options.values.difficulty = 2
	game.launch()

func pursue(n):
	var a = game.fleet.counter
	var p = a.host.pos
	var aim = Vector2(p.x+cos(a.host.age*(.68+game.sector*.13))*61,602+sin(game.elapsed*1.8)*57)
	if a.kind==5:
		aim = a.planets.focus
	elif a.kind==0 and a.radius()<game.pilot.distance_to(a.origin)+58:
		aim = a.origin+Vector2.from_angle(a.heading)*495
	game.point_ship(aim)
	if game.charged.reserve>=3 and a.kind<0:
		game.charged.requested = true

func run():
	var args = OS.get_cmdline_user_args()
	var length = int(args[0]) if args else 1130
	seed(185)
	game = Pilot.new()
	game.save_path = "user://showcase-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.music.preview = 4
	game.set_music()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	for frame in length:
		match frame:
			60: outfitting()
			94: game.yard.experiment()
			143: game.yard.inspection.expanded = true
			188: game.yard.inspection.expanded = false
			210:
				flight(0,2)
				game.elapsed = 21
				game.start_wave(2)
				game.leg_time = game.Routes.INTERVALS[0]-.4
				game.beat = 1
			354:
				flight(2,3)
				game.elapsed = 108
				game.start_wave(5)
			489:
				flight(1,1,2)
				game.elapsed = 160
				game.start_wave(7)
			750:
				flight(0,1)
				game.elapsed = 178
				game.start_wave(7)
		if game.yard.visible:
			game.yard.inspection.orbit(Vector2(-1.9,.35*sin(frame*.055)))
		if game.flying:
			for subframe in 2:
				if not game.flying:
					break
				if frame<354:
					var x = 730+333*sin((frame-210)*.054)
					if game.squadrons.leader and game.squadrons.t>1.22:
						x = game.squadrons.station(2).x
					game.point_ship(Vector2(x,623+65*sin(frame*.043)))
					if frame==270:
						game.support.command(game,0)
				elif frame<489:
					game.point_ship(Vector2(740+420*sin((frame-354)*.041),637+72*sin(frame*.052)))
					if frame==405:
						game.support.command(game,0)
				else:
					pursue(frame)
				game.step(1.0/60)
		if frame%30==0 or game.fleet.ending and game.fleet.time<.04:
			var b = game.fleet.counter
			print(frame," / wave ",game.wave," / hits ",game.hits," / counter ",b.kind," / boss ",int(b.host.hp) if b.host else -1," / ",game.outcome)
		await process_frame
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	quit()
