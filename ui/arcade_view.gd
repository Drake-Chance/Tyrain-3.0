extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Port = preload("res://ui/explore_fx_port.gd")
const Gate = preload("res://ui/explore_fx_gate.gd")
const Combat = preload("res://ui/explore_fx_combat.gd")
const Hits = preload("res://ui/explore_fx_hits.gd")
const ATLAS = "res://assets/freeport.png"
const Deck = preload("res://ui/explore_fx_deck.gd")
const CROPS = [Rect2(6,4,613,567),Rect2(620,121,634,325),Rect2(13,574,609,653),Rect2(624,573,630,626)]
const GOLD = Color("ffcb69")
const SCREEN = Rect2(-150,-150,1740,1200)

static func prepare(c,area):
	# Draws never instantiate a new playfield for a portal preview. Only the
	# destination paintings for this region go to the shared texture queue.
	c.hero.trail.clear()
	var images = [ATLAS,"res://sky.png",c.SCENERY]
	if area==Sector.PORT:
		images.append(Port.Freight.ART)
	else:
		images.append_array([c.FLEET,c.MUNITIONS,c.STRUCTURES,Hits.Burns.ATLAS])
		if area in [Sector.CINDER,Sector.MERCY,Sector.COURT]:
			images.append(Deck.DECK)
		if area in [Sector.CINDER,Sector.MERCY,Sector.COURT,Sector.DRIFT]:
			images.append(Deck.LIVES)
		for site in c.gear.arcade.gates.catalog():
			if site.area==area:
				images.append(Gate.destination(c,site))
	c.Textures.request(images)

static func sprite(c,i,p,width,tint=Color.WHITE):
	var src = CROPS[i]
	var atlas = c.Textures.fetch(ATLAS)
	var size = src.size*(width/src.size.x)
	var ratio = atlas.get_width()/1254.0
	c.draw_texture_rect_region(atlas,Rect2(p-size*.5,size),Rect2(src.position*ratio,src.size*ratio),tint)

static func background(c,area):
	var quiet = c.options.values.reduced_motion
	var t = 0.0 if quiet else c.clock
	var travel = c.CENTER-c.offset()
	var tint = Color("cfdffa") if area==Sector.PORT else Color("93dafa") if area==Sector.DRIFT else Color("ffa29a")
	var shift = Vector2.ZERO if quiet else travel*.071
	c.draw_texture_rect(c.Textures.fetch("res://sky.png"),Rect2(Vector2(-180,-112)-shift,Vector2(1800,1125)),false,tint)
	c.box(0,0,1440,900,Color("04102855"))
	if area==Sector.DRIFT:
		c.halo(Vector2(315,246)-shift,487,Color("3864b945"))
		c.halo(Vector2(1234,410)-shift,503,Color("25698b4d"))
	elif area==Sector.REACH:
		c.halo(Vector2(1112,450)-shift,578,Color("ef462e4f"))
		c.halo(Vector2(390,250)-shift,550,Color("a1348740"))
	# A distant, moving starfield and close pinpricks of ice moving opposite
	# our velocity give the player two distinct speed cues in open space.
	var blur = Vector2.ZERO if quiet or not area else c.run.speed*.012
	for i in 154:
		var depth = .12+.084*(i%9)
		var p = Vector2(i*117.03+17*(i%13),i*272.8+i%7*73)-travel*(1 if quiet else depth)
		p = p.posmodv(Vector2(1470,930))-Vector2(15,15)
		var amount = .42+depth*.28+.12*sin(i+t*1.63)
		var color = Color(tint.lerp(c.ICE,depth),amount)
		if not quiet and blur.length_squared()>2:
			c.draw_line(p,p-blur*depth,color,1+depth,true)
		else:
			c.draw_circle(p,.62+depth,color)
		if i%13==0:
			c.halo(p,13,Color(tint,.5*amount))
			c.draw_line(p-Vector2(4,0),p+Vector2(4,0),Color(c.ICE,.54*amount),1,true)
			c.draw_line(p-Vector2(0,4),p+Vector2(0,4),Color(c.ICE,.54*amount),1,true)
	if not area:
		Port.dock(c,t)
		return
	for i in 38:
		var k = .24+(i%6)*.109
		var point = Vector2((i*1493)%4400-2200,(i*521)%2460-1230)
		point += c.CENTER-travel*(1 if quiet else .39+k*.61)
		if SCREEN.has_point(point):
			var spin = i*7.1+t*.014*(i%5-2)
			var zone = 0 if area==Sector.DRIFT else 1
			c.rock(point,k,spin,zone)
			for j in (i%4):
				var unit = Vector2.from_angle(i*.82+j*.42)
				c.rock(point+unit*(k*154+j*12),k*(.26-.08*j),spin*1.7+j,zone)

static func site_rect(c,site):
	if site.kind=="service":
		return Port.berth(c,site)
	var p = site.pos+c.offset()
	# Keep the nameplate clear of the aircraft on approach. The same
	# rectangle drives hover, click-to-approach and paint.
	var size = Vector2(234,56) if site.kind=="stargate" else Vector2(204,36)
	var y = 152 if site.kind in ["wreck","citadel"] else 124 if site.kind=="stargate" else 106 if site.kind=="gate" else 71
	var plate = Rect2(p+Vector2(0,y)-size*.5,size)
	if plate.end.y>798 or plate.grow(50).has_point(c.run.pos+c.offset()):
		plate.position.y -= 2*y
	return plate

static func freighter(c,site,p,pulse):
	var medical = site.to==Sector.MERCY
	var side = -1 if medical else 1
	c.halo(p,294,Color(c.AQUA if medical else c.ORANGE,.22))
	c.draw_set_transform(p,0,Vector2(side,1))
	sprite(c,1,Vector2.ZERO,490,Color("98d4f9") if medical else Color.WHITE)
	var t = 0 if c.options.values.reduced_motion else c.clock
	if medical:
		Deck.medallion(c,Vector2(-66,-45),c.AQUA)
		Deck.medallion(c,Vector2(57,66),c.AQUA)
		c.halo(Vector2(174,-28),60,Color(c.AQUA,.6))
	else:
		for nozzle in [-43,19,78]:
			c.halo(Vector2(-223,nozzle),36,Color(c.ORANGE,.46+.15*pulse))
		for n in 11:
			var k = fposmod(t*(.19+.03*(n%5))+n*.17,1.0)
			var part = Vector2(-94-k*76,-19-k*133)
			part.x += 32*sin(n*1.83+k*1.8)
			c.halo(part,17,Color(c.ORANGE,.41*(1-k)))
			c.draw_circle(part,2.8*(1-k),Color(c.ORANGE,.81*(1-k)))
	c.halo(Vector2(-127,-2),88,Color(c.RED,.37+pulse*.28))
	c.draw_set_transform(Vector2.ZERO)

static func nameplate(c,site,r,tint,locked,hot):
	var x = r.position.x
	var y = r.get_center().y
	c.cut_panel(r,c.ICE if hot else tint,6)
	c.cut_panel(r.grow(-1.2),Color("153246fb") if hot else Color("041122f5"),6)
	if site.kind in ["gate","exit"]:
		c.ring(x+24,y,8,tint,1.7)
		c.chevron(Vector2(x+24,y),tint,.42)
	elif site.kind=="wreck":
		c.draw_polyline(PackedVector2Array([Vector2(x+16,y-6),Vector2(x+16,y+6),
			Vector2(x+32,y+6),Vector2(x+32,y-6)]),tint,2,true)
		c.line(x+24,y-9,x+24,y+2,tint,1.8)
	elif site.kind=="cache":
		c.draw_rect(Rect2(x+16,y-7,15,14),tint,false,2)
		c.line(x+16,y-2,x+31,y-2,tint,1.6)
	else:
		c.ring(x+24,y,8,tint,1.7)
		c.draw_circle(Vector2(x+24,y),3,tint)
	var title = ("Locked  /  " if locked else "")+site.title
	c.middle(x+116,y+6,title,16,c.ICE if hot else tint,true)

static func paint_site(c,site):
	var p = site.pos+c.offset()
	if not SCREEN.grow(110).has_point(p):
		return
	var r = site_rect(c,site)
	var near = c.run.pos.distance_to(site.pos)<=Sector.RADIUS
	var cursor = c.get_local_mouse_position()
	var over = c.hud.panel=="" and not c.controller and (r.has_point(cursor) or cursor.distance_to(p)<(76 if site.kind=="stargate" else 52))
	var hot = over or near
	if site.kind=="service":
		Port.service(c,site,r,hot)
		return
	if site.kind=="stargate":
		Gate.paint(c,site,p,r,hot)
		return
	var locked = site.to>=0 and not c.run.record.unlocked(site.to)
	var tint = c.RED if locked else GOLD if site.kind=="cache" else c.GREEN if site.kind=="witness" else c.AQUA
	var pulse = .5 if c.options.values.reduced_motion else .5+.5*sin(c.clock*3.0)
	match site.kind:
		"wreck":
			freighter(c,site,p,pulse)
		"citadel":
			c.halo(p,222,Color(c.RED,.34+.14*pulse))
			sprite(c,2,p,284)
		"cache":
			c.halo(p,84,Color(tint,.37))
			c.draw_texture_rect_region(c.Textures.fetch(c.STRUCTURES),Rect2(p-Vector2(34,34),Vector2(68,68)),c.PADS[0][0])
		"witness":
			c.halo(p,92,Color(tint,.44))
			Deck.pod(c,p,61,Color.WHITE)
		_:
			c.halo(p,122,Color(tint,.51))
			sprite(c,3,p,150 if site.kind=="gate" else 93)
	for i in 4:
		var angle = i*PI*.5
		c.draw_arc(p,36+pulse*6,angle-.46,angle+.46,15,tint,3,true)
	nameplate(c,site,r,tint,locked,hot)

static func boundary(c,bounds,inside):
	var a = bounds.position
	var b = bounds.end
	var corners = [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]
	var tint = c.ORANGE if inside else Color("e9a861")
	for i in 4:
		var from = corners[i]
		var edge = corners[(i+1)%4]-from
		if not SCREEN.intersects(Rect2(from,edge).abs().grow(18)):
			continue
		var length = edge.length()
		c.draw_set_transform(from,edge.angle())
		if inside:
			c.box(0,-8,length,14,c.INK)
			c.box(0,0,length,4,c.STEEL)
			c.box(0,-8,length,2,tint)
		else:
			c.box(0,-970,length,970,Color("07102182"))
			c.box(0,-18,length,18,Color(tint,.06))
			c.box(0,-1,length,2,Color(tint,.44))
		var segments = roundi(length/100)
		for n in segments:
			var distance = (n+.5)*length/segments
			if not SCREEN.has_point(from+edge.normalized()*distance):
				continue
			c.box(distance-25,-2,50,3,Color(tint,.89))
			for sign_x in [-1,1]:
				c.box(distance+sign_x*33,-3,3,5,tint)
			c.halo(Vector2(distance,-1),32,Color(tint,.32))
		c.draw_set_transform(Vector2.ZERO)

static func course(c,d):
	var p = c.run.pos+d
	var t = .5 if c.options.values.reduced_motion else fposmod(c.clock*1.3,1.0)
	for coord in c.run.path:
		var q = coord+d
		c.draw_dashed_line(p,q,Color(c.AQUA,.58),1.7,10)
		var v = p.direction_to(q)
		var point = p.lerp(q,t)
		var side = v.orthogonal()*5
		c.draw_polyline(PackedVector2Array([point-v*7-side,point,point-v*7+side]),c.AQUA,2,true)
		c.draw_arc(q,13,0,TAU,28,c.AQUA,2,true)
		p = q

static func paint(c):
	var map = c.run.map
	var d = c.offset()
	background(c,map.area)
	if map.inside():
		Deck.paint(c,map.area,d)
	if map.area:
		boundary(c,Rect2(map.bounds.position+d,map.bounds.size),map.inside())
		for p in c.run.record.gates.signals(map,c.run.pos):
			Gate.beacon(c,p+d)
	for site in map.sites:
		paint_site(c,site)
	course(c,d)
	Hits.paint(c,d)
	Combat.paint(c,d)
