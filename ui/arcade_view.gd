extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Port = preload("res://ui/explore_fx_port.gd")
const Gate = preload("res://ui/explore_fx_gate.gd")
const Combat = preload("res://ui/explore_fx_combat.gd")
const Special = preload("res://ui/explore_fx_special.gd")
const Links = preload("res://ui/explore_fx_links.gd")
const Hits = preload("res://ui/explore_fx_hits.gd")
const Space = preload("res://ui/explore_fx_space.gd")
const Signals = preload("res://ui/pursuit_signals.gd")
const Bridge = preload("res://ui/bridge_signals.gd")
const Freight = preload("res://ui/convoy_signals.gd")
const Descent = preload("res://ui/salt_descent.gd")
const TideArt = preload("res://ui/tide_art.gd")
const Foundry = preload("res://ui/foundry_deck.gd")
const FoundryArt = preload("res://ui/foundry_art.gd")
const Lift = preload("res://ui/foundry_lift.gd")
const ATLAS = "res://assets/freeport.png"
const Deck = preload("res://ui/explore_fx_deck.gd")
const CROPS = [Rect2(6,4,613,567),Rect2(620,121,634,325),Rect2(13,574,609,653),Rect2(624,573,630,626)]
const GOLD = Color("ffcb69")
const SCREEN = Rect2(-150,-150,1740,1200)

static func prepare(c,area):
	# Draws never instantiate a new playfield for a portal preview. Only the
	# destination paintings for this region go to the shared texture queue.
	c.hero.trail.clear()
	var images = [ATLAS,c.SCENERY]
	if c.gear.arcade.escort>=0:
		images.append_array(Port.WingArt.ART)
	if area not in [Sector.SALT,Sector.ASH]:
		images.append(Space.SKY)
	if area==Sector.PORT:
		images.append_array(Port.art_paths(c))
	else:
		images.append_array([c.FLEET,c.MUNITIONS,c.STRUCTURES,Hits.Burns.ATLAS])
		if area in [Sector.CINDER,Sector.MERCY,Sector.COURT]:
			images.append_array([Deck.DECK,Deck.Rooms.PITS[area]])
		if area in [Sector.CINDER,Sector.MERCY,Sector.COURT,Sector.DRIFT]:
			images.append(Deck.LIVES)
		if area==Sector.DRIFT and Sector.Tide.available(c.gear.arcade):
			images.append(Descent.REEF)
		if area==Sector.SALT:
			images.append_array(TideArt.ART)
		elif area==Sector.ASH:
			images.append_array(Foundry.ART)
			images.append_array(FoundryArt.ART)
		elif not c.gear.arcade.taken.has(c.run.Pursuit.id(area)):
			images.append_array(Signals.Art.art_paths(area-1))
		if Freight.Route.Freight.available(c.gear.arcade,area):
			images.append_array(Freight.Art.PATHS)
		for site in c.gear.arcade.gates.catalog():
			if site.area==area:
				images.append(Gate.destination(c,site))
	Space.prepare(c,area,images)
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
	if area==Sector.ASH:
		return
	if area==Sector.SALT:
		var layer = c.get_node_or_null(Space.NAME)
		if layer:
			var d = c.offset()
			layer.sea.update(layer,c,t,d)
			layer.works.paint(c,d,t)
			c.halo(c.run.pos+d,82,Color("04132094"))
		return
	var travel = c.CENTER-c.offset()
	if c.run.map.inside() and Rect2(c.run.map.bounds.position+c.offset(),c.run.map.bounds.size).encloses(Rect2(0,0,1440,900)):
		return
	Space.atmosphere(c,area,t,travel,quiet)
	if not area:
		Port.dock(c,t)

static func site_rect(c,site):
	if site.kind=="service":
		return Port.berth(c,site)
	var p = site.pos+c.offset()
	if Lift.handles(c,site):
		return Lift.site_rect(c,p)
	# Keep the nameplate clear of the aircraft on approach. The same
	# rectangle drives hover, click-to-approach and paint.
	var preview = site.kind in ["stargate","descent"]
	var size = Vector2(234,56) if preview else Vector2(204,36)
	var y = 152 if site.kind in ["wreck","citadel"] else 124 if preview else 106 if site.kind=="gate" else 71
	var plate = Rect2(p+Vector2(0,y)-size*.5,size)
	if plate.end.y>798 or plate.grow(50).has_point(c.run.pos+c.offset()):
		plate.position.y -= 2*y
	# A route near the upper corners can slip behind the wing panel or
	# local map before its label clears the screen. Keep the clickable
	# rectangle and the displayed text together as the ship flies past.
	if not preview and plate.position.y<240:
		var below = 240 if plate.end.x>1152 else 0
		if plate.position.x<268 and c.run.record.enlisted():
			below = 215
		if below and plate.position.y<below:
			if p.y<80:
				return Rect2()
			plate.position.y = below
	# The southern cache and the Mint's locker border the patrol lanes.
	# Retain the clickable cargo, but yield label space to the active ship.
	if site.kind=="cache" and Freight.Craft.blocks(c,plate):
		return Rect2()
	return plate

static func on_model(c,site,relative):
	if Lift.handles(c,site):
		return Lift.contains(relative)
	return relative.length()<(76 if site.kind in ["stargate","descent"] else 52)

static func hit_site(c,site,p):
	if site_rect(c,site).has_point(p):
		return true
	if site.kind=="service" and Port.cradle(c,site,p):
		return true
	return on_model(c,site,p-(site.pos+c.offset()))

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
	if site.kind=="service":
		Port.service(c,site,r)
		return
	var near = c.run.pos.distance_to(site.pos)<=Sector.RADIUS
	var cursor = c.get_local_mouse_position()
	var over = c.hud.panel=="" and not c.controller and (r.has_point(cursor) or on_model(c,site,cursor-p))
	var hot = over or near
	if Lift.handles(c,site):
		# The pump painting is the one large backdrop not already in use
		# on Cinder. Queue it before the player reaches the lift.
		var layer = c.get_node_or_null(Space.NAME)
		if site.kind=="lift" and layer and not layer.foundry_warmed:
			c.Textures.request([Space.Heat.PLANT])
			layer.foundry_warmed = true
		Lift.paint(c,site,p,r,hot)
		return
	if site.kind=="stargate":
		Gate.paint(c,site,p,r,hot)
		return
	if site.kind=="descent":
		# Start the next two paintings as the planet comes into view.
		# The sea and orbital previews already share the other textures.
		var layer = c.get_node_or_null(Space.NAME)
		if layer and not layer.warmed:
			c.Textures.request([Space.Sea.ROCK,Space.Works.DECK])
			layer.warmed = true
		Descent.draw_site(c,site,p,r,hot)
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
	if r.has_area():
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
	c.helm.paint(c)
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
	if map.area==Sector.PORT:
		Combat.escort(c,d)
		Port.hangars(c,.0 if c.options.values.reduced_motion else c.clock)
	elif map.area==Sector.ASH:
		var t = .0 if c.options.values.reduced_motion else c.clock
		Foundry.paint(c,d,t)
		FoundryArt.floor_pass(c,d)
		Foundry.walls(c,d,t)
	elif map.inside():
		Deck.paint(c,map.area,d)
	elif map.area==Sector.SALT:
		TideArt.paint(c,d)
	if map.area and map.area!=Sector.ASH:
		boundary(c,Rect2(map.bounds.position+d,map.bounds.size),map.inside())
		for p in c.run.record.gates.signals(map,c.run.pos):
			Gate.beacon(c,p+d)
	for site in map.sites:
		paint_site(c,site)
	c.lantern.paint(c)
	var layer = c.get_node_or_null(Space.NAME)
	var hint
	if c.run.scenery and layer:
		hint = layer.fixtures.floor_pass(c,d)
	if map.area==Sector.SALT:
		c.brine.paint(c,d)
	course(c,d)
	Freight.paint(c,c.run.convoy,d)
	if map.area:
		Links.floor_pass(c,d)
		Special.paint(c,d)
	Hits.paint(c,d)
	if layer:
		if c.run.scenery:
			layer.fixtures.active_pass(c,d,hint)
		if c.run.pursuit.active:
			Signals.paint(c,d,c.run.pursuit,layer.mines)
		if map.inside():
			# The boss sits in the easternmost room. Request the atlases
			# across the aisle, where earlier gate textures can be retired.
			if not layer.warmed and not c.run.bridge.won and c.run.pos.x>380:
				c.Textures.request(Bridge.Art.paths(map.area))
				layer.warmed = true
			Bridge.paint(c,d,c.run.bridge,layer.marks)
	Combat.paint(c,d)
	if map.area:
		Links.paint(c,d)
