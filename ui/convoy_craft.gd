extends RefCounted

const Art = preload("res://ui/convoy_art.gd")
const Route = preload("res://world/orbital_convoy.gd")
const Signals = preload("res://ui/pursuit_signals.gd")
const INK = Art.INK
const GOLD = Art.GOLD
const MINT = Art.MINT
const DRIFT = Color("48caff")
const REACH = Color("ff7156")

static func status(route):
	if route.stage==Route.BOARD:
		if route.distance<=route.tether:
			return "TRANSFER   %d%%"%floori(route.progress*100)
		if route.progress>0:
			return "RECONNECT   %d%%"%floori(route.progress*100)
		return "CLOSE TO BOARD"
	if route.stage==Route.PATROL:
		return "INTERCEPT" if route.tracked else "MINISTRY CONVOY"
	if route.wake:
		return "WAKE DISCHARGE" if route.wake.live else "WAKE LOCKED"
	if route.exposed:
		return "DRIVE  %d    /    %d%%"%[route.disabled+1,ceili(route.hauler.drives[route.disabled]*100)]
	if route.distance>Route.OUTER:
		return "CATCH UP"
	if route.distance<Route.INNER:
		return "DROP BACK"
	return "GET BEHIND"

static func nameplate(c,route,d):
	var e = route.hauler
	if not e or route.claimed or not Art.PLAYFIELD.has_point(e.pos+d):
		return Rect2()
	return Art.plate(e.pos+d,c.run.pos+d,e.aim,c.radio.left>0,route.stage==Route.BOARD)

static func blocks(c,plate):
	var route = c.run.convoy
	if not route.hauler or route.claimed:
		return false
	var d = c.offset()
	if plate.grow(152 if route.stage==Route.BOARD else 90).has_point(route.hauler.pos+d):
		return true
	if route.active and c.radio.left>0 and plate.intersects(c.radio.LINK.grow(7)):
		return true
	return plate.grow(9).intersects(nameplate(c,route,d))

static func title(c,route,d):
	var plate = nameplate(c,route,d)
	if not plate.has_area():
		return
	var e = route.hauler
	var x = plate.position.x
	var y = plate.position.y
	var board = route.stage==Route.BOARD
	var ink = c.RED if route.wake else MINT if route.exposed or board else GOLD
	c.cut_panel(plate.grow(2),Color(INK,.8),6)
	c.cut_panel(plate,ink,6)
	c.cut_panel(plate.grow(-1.3),Color("071122f5"),6)
	c.box(x+2,y+2,32,40,Color(ink,.1))
	Art.badge(c,Vector2(x+18,y+22),12,ink)
	c.label(x+41,y+19,e.title,17,c.ICE,true)
	c.caption(x+41,y+37,status(route),15,ink)
	if board:
		c.meter(x+6,y+43,172,route.progress,MINT,5)
		return
	for i in 2:
		var tone = MINT if route.exposed and i==route.disabled else GOLD
		c.meter(x+6+i*89,y+43,83,e.drives[i],tone,5)

static func socket(position,forward,drive):
	return position+Art.DRIVES[drive].rotated(Vector2.DOWN.angle_to(forward))

static func streak(c,path,width,ink):
	var shape = PackedVector2Array()
	var gradient = PackedColorArray()
	var last = path.size()-1
	for side in [-1,1]:
		for i in path.size():
			var j = i if side<0 else last-i
			var k = float(j)/last
			var normal = path[maxi(j-1,0)].direction_to(path[mini(last,j+1)]).orthogonal()
			shape.append(path[j]+normal*side*maxf(.5,width*(1-k)))
			gradient.append(Color(ink,ink.a*(1-k)))
	c.draw_polygon(shape,gradient)

static func plumes(c,route,d,still):
	var e = route.hauler
	var ink = REACH if route.hard else DRIFT
	var length = 34.0 if still else 41+e.motion.length()*.31+5*sin(e.age*19)
	var steps = 1 if still else 8
	var trails = [PackedVector2Array(),PackedVector2Array()]
	# Sampling the actual lane at shorter arc lengths avoids a straight
	# wake clipping through the inside engine during the hairpin turns.
	for j in steps+1:
		var k = j/float(steps)
		var pose = [e.pos-e.aim*k*length,e.aim] if still else route.sample(route.travel-length*k)
		for i in 2:
			trails[i].append(socket(pose[0],pose[1],i)+d)
	for i in 2:
		if e.drives[i]<=0:
			continue
		var tail = trails[i]
		streak(c,tail,14,Color(ink,.81))
		streak(c,tail,6,Color(c.ICE,.91))
		c.halo(tail[0],62,Color(ink,.88))

static func nozzle(c,route,i,t,still,quiet):
	var health = route.hauler.drives[i]
	var socket_pos = Art.DRIVES[i]
	if health>0:
		var count = 3 if route.hard else 2
		var ink = REACH if route.hard else DRIFT
		for j in count:
			var port = socket_pos+Vector2((j-(count-1)*.5)*(15 if count==3 else 18),-9)
			c.halo(port,22,Color(ink,.89))
			c.draw_circle(port,3.3,Color.WHITE)
		if route.stage==Route.CHASE and route.disabled==i:
			var accent = MINT if route.exposed else GOLD
			for side in [-1,1]:
				var wing = Vector2.RIGHT*side
				Signals.chevron(c,socket_pos+wing*26,-wing,7,accent)
			c.draw_arc(socket_pos,23,-PI*.5,-PI*.5+TAU*health,40,Color(accent,.93),2.4,true)
	else:
		# A stopped drive has a charred housing and a broken feed line.
		c.halo(socket_pos,41,Color("180715bf"))
		c.draw_line(socket_pos-Vector2(6,7),socket_pos+Vector2(6,7),c.ORANGE,3,true)
		c.draw_line(socket_pos+Vector2(6,-7),socket_pos+Vector2(-6,7),c.ORANGE,3,true)
		if not still and not quiet:
			for j in 3:
				var k = fposmod(t*1.58+j*.331,1.0)
				var q = socket_pos+Vector2((j-1)*19*k,-34*k)
				c.draw_line(q,q+Vector2(0,-4),Color(c.ORANGE,1-k),2,true)

static func cable(c,p,pilot,route,still):
	# Draw the transfer over the cargo lock and under the pilot. At the
	# closest approach the hull silhouettes otherwise hide the entire line.
	if route.stage!=Route.BOARD or route.distance>route.tether or route.distance<23:
		return
	var normal = p.direction_to(pilot).orthogonal()
	c.draw_line(p,pilot,Color(MINT,.2),23,true)
	for side in [-1,1]:
		var a = p+normal*(13*side)
		var b = pilot+normal*(6*side)
		c.draw_line(a,b,Color(INK,.74),5,true)
		c.draw_line(a,b,MINT,2.2,true)
		var packet = .39 if still else fposmod(c.clock*1.26+.26*side,.67)+.18
		var tip = a.lerp(b,packet)
		c.draw_line(a.lerp(b,packet-.12),tip,c.ICE,3.5,true)
		c.halo(tip,12,Color(MINT,.76))

static func carrier(c,route,d):
	var e = route.hauler
	var area = c.run.map.area
	var p = e.pos+d
	var basis = Transform2D(Vector2.DOWN.angle_to(e.aim),p)
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	var t = 0.0 if still else e.age
	c.halo(p,121,Color(INK,.89))
	c.halo(p,107,Color(MINT if route.exposed else GOLD,.32))
	Art.fuselage(c,basis.translated(Vector2(8,12)),Color("020513ba"))
	var tint = Color(1.8,1.68,1.53) if e.flash>0 and not quiet else Color.WHITE
	var hatch = 0.0
	if route.disabled==2:
		hatch = 1.0 if still else 1-smoothstep(0,.55,route.coast)
	Art.body(c,basis,area,e.drives,hatch,tint)
	c.draw_set_transform_matrix(basis)
	for i in 2:
		nozzle(c,route,i,t,still,quiet)
	var beacon = .53+.34*sin(t*4.77)
	for side in [-1,1]:
		var lamp = Vector2(side*54,19)
		c.halo(lamp,19,Color(GOLD,beacon))
		c.draw_line(lamp,lamp+Vector2(0,5),c.ICE,1.6)
	if route.stage==Route.CHASE:
		# The cutout is the same arc as the vulnerable cone.
		var start = -PI*.5+Route.REAR
		var finish = PI*1.5-Route.REAR
		c.draw_arc(Vector2.ZERO,79,start,finish,55,INK,5,true)
		c.draw_arc(Vector2.ZERO,79,start,finish,55,Color(GOLD,.86),2.2,true)
		c.draw_arc(Vector2.ZERO,76,start,finish,55,Color(GOLD,.18),8)
	elif route.stage==Route.BOARD:
		c.halo(Vector2.ZERO,49,Color(MINT,beacon))
	c.draw_set_transform(Vector2.ZERO)
	cable(c,p,c.run.pos+d,route,still)

static func guard(c,e,p):
	# Match the guard's 24 px radius, independent of whether its atlas
	# cell belongs to a dart or a heavy interceptor.
	var art = c.Textures.fetch(c.FLEET)
	var src = c.FIGHTERS[e.kind][0]
	var size = src.size*(e.radius*2.18/maxf(src.size.x,src.size.y))
	var box = Rect2(-size*.5,size)
	var angle = Vector2.DOWN.angle_to(e.aim)
	c.draw_set_transform(p+Vector2(4,7),angle)
	c.draw_texture_rect_region(art,box,src,Color("030815ba"))
	c.draw_set_transform(p,angle)
	for sign_x in [-1,1]:
		var outlet = Vector2(size.x*sign_x*.22,-size.y*.36)
		var points = PackedVector2Array([outlet+Vector2(-3.6,0),outlet+Vector2(3.6,0),outlet+Vector2.UP*20])
		c.draw_polygon(points,PackedColorArray([GOLD,GOLD,Color(GOLD,.16)]))
		c.halo(outlet,13,Color(GOLD,.71))
		c.draw_line(outlet,outlet+Vector2.UP*10,c.ICE,1.8,true)
	var tint = Color(1.95,1.84,1.78) if e.flash>0 and not c.options.values.low_flash else Color.WHITE
	c.draw_texture_rect_region(art,box,src,tint)
	for side in [-1,1]:
		for j in 2:
			var point = Vector2(side*size.x*.31,-7+j*5)
			c.draw_line(point,point+Vector2(-6*side,4),INK,4,true)
			c.draw_line(point,point+Vector2(-6*side,4),GOLD,2.4,true)
	c.draw_set_transform(Vector2.ZERO)
	if e.engaged or e.hp<e.max:
		c.box(p.x-22,p.y-37,44,6,INK)
		c.meter(p.x-21,p.y-36,42,e.hp/float(e.max),GOLD,4)
