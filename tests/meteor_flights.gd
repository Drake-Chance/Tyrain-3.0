extends "res://tests/hunts.gd"

func run():
	var g = Pilot.new()
	g.save_path = "user://ores-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.front.hide()
	g.muted = true
	for level in [1,3]:
		for pair in 9:
			var strategy = pair%3
			g.options.values.difficulty = level
			prepare(g,0 if level==1 else 4)
			g.sector = pair/3
			if level==1:
				g.gear = g.Gear.new()
				seed(185)
				g.gear.initial()
			g.launch()
			g.start_wave(6)
			g.elapsed = 183
			g.low = g.hull
			g.hits = 0
			for tick in 60*32:
				if not g.flying:
					break
				aim(g,tick,g.sector)
				if strategy and tick%4==0:
					for rock in g.meteor.bodies:
						if not rock.core or rock.pos.y>675:
							continue
						var x = rock.pos.x+rock.v.x*(700-rock.pos.y)/(rock.v.y+840)
						if strategy==2 and rock.pos.y>365:
							g.point_ship(rock.pos+Vector2(0,-106))
							if rock.pos.distance_to(g.pilot)<187:
								g.controls.dash_requested = true
						else:
							g.point_ship(Vector2(x,722))
						break
				g.step(1.0/60)
			print(g.Challenge.NAMES[level],"   sector ",g.sector,"   style ",strategy,"  cores ",g.meteor.ore,"   rammed ",g.meteor.rammed,"   blocked ",g.meteor.cover,"   hits ",g.hits,"   hull ",roundi(g.hull),"   earned ",g.meteor.prize!=null)
	g.stop_audio()
	DirAccess.remove_absolute(g.save_path)
	DirAccess.remove_absolute(g.options.path)
	quit()
