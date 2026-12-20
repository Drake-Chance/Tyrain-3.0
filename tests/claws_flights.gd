extends "res://tests/survival.gd"

func run():
	var g = Pilot.new()
	g.save_path = "user://razors-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.front.hide()
	g.muted = true
	for zone in [1,3]:
		for style in [1,2,4]:
			for hunt in [false,true]:
				g.options.values.difficulty = zone
				prepare(g,style)
				g.hive.pending = true
				g.launch()
				g.hive.enter(g,4)
				g.hive.mutations = [0,3,5,4]
				g.low = g.hull
				g.hits = 0
				for tick in 60*126:
					if not g.flying:
						break
					if not g.fleet.ending:
						fly(g,tick,false)
						if g.charged.reserve>=3:
							g.charged.requested = true
						if g.hive.pincers.arms.any(func(a):return a.t>=0 and a.t<1.38):
							g.pulse()
						var arms = g.hive.pincers.arms
						if hunt and arms and tick%5==0:
							var e = arms.front()
							var x = e.pos.x
							var y = 680+sin(tick*.08)*95
							if e.t>=0 and e.t<2 and absf(x-e.target.x)<93:
								x += 146 if e.target.x<720 else -146
							g.point_ship(Vector2(x,y))
					g.step(1.0/60)
				print(g.Challenge.NAMES[zone]," / build ",style,"   hunt ",hunt,"   ",g.outcome,"  ",roundi(g.elapsed),"s   hits ",g.hits,"   low ",roundi(g.low),"   claws ",g.hive.pincers.severed,"   stops ",g.hive.pincers.interruptions)
	g.stop_audio()
	DirAccess.remove_absolute(g.save_path)
	DirAccess.remove_absolute(g.options.path)
	quit()
