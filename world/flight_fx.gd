extends RefCounted

# Hardware art and physics share the 336-unit ship drawing. A discharge tracks
# the current port, while the projectile keeps its original world trajectory.
const Hardware = preload("res://world/hardware.gd")
const Pose = preload("res://world/kestrel.gd")
const Hull = preload("res://world/airframes.gd")
const SCALE = .252
const LIFE = .22
const GUN = [Color("59f0ff"),Color("69deff"),Color("ffb367"),Color("b98cff"),Color("ff6745"),Color("87ffa3")]
var barrels = 0.0
var mode = 0
var tubes = [0.0,0.0]
var trail = []
var drift = 0.0

func reset():
	drift = 0
	barrels = 0
	tubes.fill(0.0)
	trail.clear()

func pose(game):
	return Pose.frame_index(0.0 if game.options.values.reduced_motion else game.bank)

func mount(game,index,side):
	var id = game.gear.airframe
	var point = Hardware.port(id,index,side,pose(game))
	if index==0 or index==1:
		point.y -= Hardware.SIZES[index].y*.45
	return game.pilot+point*SCALE*Hull.SPAN[id]

func tube(game,side):
	tubes[0 if side<0 else 1] = .15
	return mount(game,1,side)

func fire(n):
	mode = n
	barrels = .088 if mode!=4 else .124

func nozzle(game,side):
	var id = game.gear.airframe
	var socket = Hull.OUTLET[id]
	return game.pilot+Vector2(Pose.project(side*socket.x,socket.z,pose(game)),socket.y)*SCALE*Hull.SPAN[id]

func tick(game,dt):
	barrels = maxf(0.0,barrels-dt)
	for i in 2:
		tubes[i] = maxf(0.0,tubes[i]-dt)
	if game.options.values.reduced_motion or not game.gear.equipped[6]:
		trail.clear()
		return
	drift += dt*(420 if game.burst_time>0 else 260)
	# Keep a short world-space history. Particles drift down at exhaust
	# speed while the pilot and projected nozzles move independently.
	while trail and game.elapsed-trail.front().time>=LIFE:
		trail.pop_front()
	if trail and game.elapsed-trail.back().time<.015:
		return
	var jet = Hardware.exhaust(game.gear.equipped[6],game.gear.airframe)
	var boost = game.burst_time>0
	if game.overdrive>0:
		jet = jet.lerp(Color("ffb13f"),.53)
	trail.append({"time":game.elapsed,"drift":drift,"ports":[nozzle(game,-1),nozzle(game,1)],"boost":boost,"ink":jet})

func draw_trails(game):
	if game.options.values.reduced_motion or trail.is_empty():
		return
	for side in 2:
		var start = nozzle(game,side*2-1)
		var jet = PackedVector2Array()
		var soft = PackedColorArray()
		var hot = PackedColorArray()
		jet.append(start)
		var ink = trail.back().ink
		soft.append(Color(ink,.36))
		hot.append(Color(ink.lightened(.55),.76))
		for i in range(trail.size()-1,-1,-1):
			var point = trail[i]
			var age = game.elapsed-point.time
			if age<=0:
				continue
			var r = clampf(age/LIFE,0.0,1.0)
			var pressure = 1.3 if point.boost else .83
			var center = point.ports[side]+Vector2.DOWN*(drift-point.drift)
			if (center-jet[-1]).length_squared()>72*72:
				break
			jet.append(center)
			soft.append(Color(point.ink,.31*pressure*(1-r)))
			hot.append(Color(point.ink.lightened(.52),.79*pressure*(1-r)*(1-r)))
		if jet.size()>2:
			var raw = jet.duplicate()
			for j in range(1,jet.size()-1):
				jet[j] = (raw[j-1]+raw[j]*2.0+raw[j+1])*.25
		if jet.size()>1:
			game.draw_polyline_colors(jet,soft,10,true)
			game.draw_polyline_colors(jet,hot,3.0,true)

func flash(game,p,amount,color):
	var a = amount*.28 if game.options.values.low_flash else amount
	game.halo(p,21.0+12*a,Color(color,.62*a))
	var stem = p+Vector2.UP*(7+15*a)
	game.draw_line(p,stem,Color(color,.87*a),5,true)
	game.draw_line(p,stem,Color(game.ICE,a),1.6,true)
	game.draw_circle(p,3.0*a,Color(game.ICE,a))

func draw(game):
	for side in [-1,1]:
		var i = 0 if side<0 else 1
		if tubes[i]>0 and game.gear.equipped[1]:
			var color = game.Gear.Bio.BIO if game.Gear.Bio.alien(game.gear.equipped[1]) else Color("ffac45")
			flash(game,mount(game,1,side),tubes[i]/.15,color)
		if barrels>0 and game.gear.equipped[0]:
			var color = game.Gear.Bio.BIO if game.Gear.Bio.alien(game.gear.equipped[0]) else GUN[mode]
			var p = mount(game,0,side)
			var amount = minf(1.0,barrels/.088)
			if mode==1 or game.gear.legendary(0):
				flash(game,p,amount,color)
			if mode!=1:
				var nose = game.muzzle(0,-34)
				game.draw_line(p,nose,Color(color,amount*.22 if game.options.values.low_flash else amount*.64),2,true)
				if side==1:
					flash(game,nose,amount,color)
