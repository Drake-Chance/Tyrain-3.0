extends "res://tests/hunts.gd"

func fly(g,style,mode,zone,rank):
	g.options.values.difficulty = 3 if rank else 2
	prepare(g,style)
	g.sector = zone
	g.command.pending = rank
	g.launch()
	g.start_wave(5)
	g.leg_time = g.duration()
	g.beat = 8
	g.enemies.clear()
	g.step(1.0/60)
	g.low = g.hull
	g.hits = 0
	var w = g.wyrm
	for tick in 60*27:
		if not g.flying or not w.active:
			break
		if mode>0:
			var target = w.organs[0]
			if mode==2:
				for i in range(1,4):
					if w.organs[i].hp>0:
						target = w.organs[i]
						break
			if tick%5==0:
				var aim_x = target.pos.x+(target.pos.x-w.skeleton[target.node*4+1].x)*1.75
				g.point_ship(Vector2(clampf(aim_x,101,1339),710+57*cos(w.timer*2.71)))
			if g.charged.reserve>=3:
				g.charged.requested = true
			if g.shots.filter(func(b):return b.bad).size()>=7:
				g.pulse()
			if w.timer>2.4:
				g.support.command(g,0)
				if g.shield<30:
					g.support.command(g,1)
				if g.special.cooldown<=0:
					g.special.activate(g)
		g.step(1.0/60)
	print("Zone %d   rank %d   build %d   %s   hearts %d   %s   %.1fs   hits %d   hull %d"%[zone,rank,style,["park","head","hunt"][mode],w.broken,"prize" if w.prize else "down" if w.defeated else "escaped" if g.flying else "lost",w.timer,g.hits,g.hull])
	if g.flying:
		g.finish(false)

func run():
	var g = Pilot.new()
	g.save_path = "user://wyrm-flights-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.front.hide()
	g.muted = true
	for rank in [0,5]:
		for zone in 3:
			var styles = [0,1,2,3,4] if "all" in OS.get_cmdline_user_args() else [[1,2,4][zone]]
			for style in styles:
				for mode in 3:
					fly(g,style,mode,zone,rank)
	g.stop_audio()
	DirAccess.remove_absolute(g.options.path)
	quit()
