extends "res://tests/first_sortie.gd"

# Compare actual equipment copies using the same player decisions a pilot
# can make on the practice screen. Do not give the starter weapons extra XP.
func try_ship(g,ship,id,style,roll):
	issue(g,style,roll)
	var items = (g.gear.equipped+g.gear.supports).duplicate(true)
	seed(roll)
	var dodge = "dodge" in OS.get_cmdline_user_args()
	var loan = "loaner" in OS.get_cmdline_user_args()
	ship.choices[id] = 0 if loan else 1
	ship.ace[id] = "ace" in OS.get_cmdline_user_args()
	ship.begin(id)
	for i in 60*(ship.TIME[id]+1):
		if ship.result:
			break
		if i%5==0:
			if id==ship.ORE:
				for body in ship.meteor.bodies:
					if body.core:
						ship.point_ship(Vector2(body.pos.x,706))
						break
			elif id==ship.HEART:
				if ship.wyrm.broken==3 and ship.wyrm.active:
					ship.point_ship(Vector2(ship.wyrm.organs[0].pos.x,640))
				for node in ship.wyrm.organs:
					if node.node and node.hp>0:
						ship.point_ship(Vector2(node.pos.x,739))
						break
			elif ship.hive.pincers.arms:
				var claw = ship.hive.pincers.arms.front()
				var point = Vector2(claw.pos.x,715)
				if dodge:
					point.y = 676+sin(i*.08)*95
					if claw.t>=0 and claw.t<2 and absf(point.x-claw.target.x)<93:
						point.x += 146 if claw.target.x<720 else -146
				ship.point_ship(point)
		if ship.charged.reserve>=3 and (id!=ship.CLAW or ship.elapsed>3):
			ship.charged.requested = true
		if ship.ace[id]:
			if dodge and id==ship.CLAW:
				if ship.hive.pincers.arms.any(func(a):return a.t>=0 and a.t<1.38):
					ship.pulse()
			elif ship.shots.filter(func(s):return s.bad).size()>=8:
				ship.pulse()
			if ship.special.kind>=0 and ship.special.cooldown<=0 and ship.elapsed>(8.9 if dodge and id==ship.CLAW else 1.8):
				ship.special.activate(ship)
			if ship.shield<20:
				ship.support.command(ship,1)
		ship.advance(1./60)
	print("%s %d %-10s %d / %d %.2f s  hull %d / %d"%[ship.TOPICS[id],roll,"Loaner" if loan else STYLES[style],ship.progress(),ship.target(),ship.elapsed,maxi(0,ship.hull),ship.stats[5]])
	ship.leave()
	return ship.result!="" and not ship.visible and ship.source==int(not loan) and g.gear.equipped+g.gear.supports==items

func run():
	var g = Pilot.new()
	g.save_path = "user://practice-builds-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.muted = true
	g.front.exercises()
	var ex = g.front.exercise
	var ok = true
	for n in [185,929,1731]:
		for id in [ex.ORE,ex.HEART,ex.CLAW]:
			for style in (1 if "loaner" in OS.get_cmdline_user_args() else STYLES.size()):
				ok = try_ship(g,ex,id,style,n) and ok
	g.stop_audio()
	DirAccess.remove_absolute(g.options.path)
	quit(0 if ok else 1)
