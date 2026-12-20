extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const ATLAS = "res://assets/freeport.png"
const DECK = "res://assets/deck.png"
const CROPS = [Rect2(6,4,613,567),Rect2(620,121,634,325),Rect2(13,574,609,653),Rect2(624,573,630,626)]
const GOLD = Color("ffcb69")
const SCREEN = Rect2(-150,-150,1740,1200)
const DECKS = ["AFT","HOLD","BAY","CORE","BRIDGE"]

static func sprite(c,i,p,width,tint=Color.WHITE):
	var src = CROPS[i]
	var atlas = c.Textures.fetch(ATLAS)
	var size = src.size*(width/src.size.x)
	var ratio = atlas.get_width()/1254.0
	c.draw_texture_rect_region(atlas,Rect2(p-size*.5,size),Rect2(src.position*ratio,src.size*ratio),tint)

static func background(c,area):
	var travel = c.run.pos
	var quiet = c.options.values.reduced_motion
	var tint = Color("d0d9fa") if area==0 else Color("90cada") if area==1 else Color("e39794")
	var shift = Vector2.ZERO if quiet else travel*.071
	c.draw_texture_rect(c.Textures.fetch("res://sky.png"),Rect2(Vector2(-180,-112)-shift,Vector2(1800,1125)),false,tint)
	c.box(0,0,1440,900,Color("04102866"))
	for i in 110:
		var p = Vector2(i*117.03,i*272.8)-travel*(.16+.06*(i%6))
		p = p.posmodv(Vector2(1440,900))
		c.draw_circle(p,.72+.27*(i%4),Color(c.ICE,.56))
		if i%12==0:
			c.halo(p,9,Color(tint,.46))
	if area==0:
		for sign_x in [-1,1]:
			c.outpost(Vector2(720+sign_x*568,455+sign_x*80),.89,sign_x,0,c.clock)
			c.rock(Vector2(720-sign_x*581,458+sign_x*211),.77,sign_x,0)
		c.halo(c.CENTER,546,Color("50baff6c"))
		c.draw_arc(c.CENTER,328,0,TAU,132,Color(c.AQUA,.24),2,true)
		sprite(c,0,c.CENTER,707,Color("b9cbe4"))
		for i in 5:
			var angle = (0 if quiet else c.clock*.065)+i*1.26
			var p = c.CENTER+Vector2.from_angle(angle)*328
			c.draw_arc(c.CENTER,328,angle-.36,angle,15,Color(c.AQUA,.57),2,true)
			c.halo(p,18,c.AQUA)
			c.draw_circle(p,2,c.ICE)
		return
	for i in 50:
		var p = Vector2((i*1493)%4400-2200,(i*521)%2460-1230)
		p = p+c.CENTER-travel*(.54+i%4*.13)
		if SCREEN.has_point(p):
			c.rock(p,.26+(i%5)*.14,i*7.1,0 if area==1 else 1)

static func divider(c,rect,color,locked):
	c.draw_rect(Rect2(rect.position+Vector2(7,10),rect.size),Color("05101db3"))
	c.frame(rect,c.INK,Color("556979"))
	var horizontal = rect.size.x>rect.size.y
	var w = minf(rect.size.x,rect.size.y)
	var h = maxf(rect.size.x,rect.size.y)
	var deck_art = c.Textures.fetch(DECK)
	var k = deck_art.get_width()/1402.0
	var crop = Rect2(Vector2(60,6)*k,Vector2(133,246)*k)
	var n = maxi(1,roundi(h/79))
	var length = h/n
	c.draw_set_transform(rect.position+Vector2(0,w) if horizontal else rect.position,-PI/2 if horizontal else 0.0)
	for i in n:
		var y = i*length
		c.draw_texture_rect_region(deck_art,Rect2(2,y,w-4,length),crop,Color("ff716c") if locked else Color("c4d3ed"))
		c.box(0,y,w,5,c.STEEL)
		c.box(2,y+1,w-4,1,c.SILVER)
		for x in [2,w-5]:
			c.box(x,y+length*.22,3,length*.56,color)
			c.halo(Vector2(x,y+length*.5),33,Color(color,.47))
	c.draw_set_transform(Vector2.ZERO)

static func deck(c,area,d):
	var color = [c.ORANGE,c.AQUA,c.RED][[2,3,5].find(area)]
	var tint = [Color("ffceb6"),Color("bceeff"),Color("ffc5ca")][[2,3,5].find(area)]
	var map = c.run.map
	for i in 15:
		var center = map.paths.get_point_position(i)+d
		if not SCREEN.grow(400).has_point(center):
			continue
		var r = Rect2(center-Sector.ROOM*.5,Sector.ROOM)
		c.draw_texture_rect(c.Textures.fetch(DECK),r,false,tint)
		c.halo(center+Vector2(0,-180),336,Color(color,.1))
		c.middle(center.x,center.y+10,DECKS[i%5]+"   /   %02d"%(i+1),31,Color(tint,.23),true)
		# Dock equipment sits off the central travel lanes.
		for side in [-1,1]:
			var p = center+Vector2(289*side,208*(1 if i%2 else -1))
			if area==2:
				var atlas = c.Textures.fetch(ATLAS)
				var scale_factor = atlas.get_width()/1254.0
				var crop = Rect2(Vector2(755,183)*scale_factor,Vector2(265,73)*scale_factor)
				for j in 2:
					var box = Rect2(p+Vector2(-76,-42+45*j),Vector2(152,41))
					c.draw_rect(Rect2(box.position+Vector2(5,6),box.size),Color("040812ae"))
					c.draw_texture_rect_region(atlas,box,crop,Color("ecd2c0"))
			else:
				var crop = c.PADS[2 if area==3 else 0][0]
				c.draw_texture_rect_region(c.Textures.fetch(c.STRUCTURES),Rect2(p-Vector2(47,47),Vector2(94,94)),crop,Color("8ea5bc"))
	for wall in map.walls:
		var r = Rect2(wall.position+d,wall.size)
		if SCREEN.intersects(r):
			divider(c,r,c.RED if wall==Sector.DOOR else color,wall==Sector.DOOR)
	if map.seal:
		var p = Sector.DOOR.get_center()+d
		c.frame(Rect2(p-Vector2(93,17),Vector2(186,34)),c.INK,c.RED)
		c.middle(p.x,p.y+6,"Bridge key required",16,c.RED,true)

static func site_rect(c,site):
	var p = site.pos+c.offset()
	if site.kind=="service":
		var out = Vector2(signf(site.pos.x)*78,signf(site.pos.y)*32)
		return Rect2(p+out-Vector2(115,31),Vector2(230,62))
	var y = 134 if site.kind in ["wreck","citadel"] else 88 if site.kind=="gate" else 53
	return Rect2(p+Vector2(-102,y),Vector2(204,36))

static func paint_site(c,site):
	var p = site.pos+c.offset()
	var r = site_rect(c,site)
	var near = c.run.pos.distance_to(site.pos)<=Sector.RADIUS
	var over = c.hud.panel=="" and r.has_point(c.get_local_mouse_position())
	var hot = over or near
	if site.kind=="service":
		var tint = [c.AQUA,GOLD,Color("d595ff"),c.GREEN,c.ORANGE,c.AQUA][site.to]
		if hot:
			c.halo(r.get_center(),162,Color(tint,.38))
		c.frame(r,Color("132d42fb") if hot else Color("05111cf3"),c.ICE if hot else tint)
		var x = r.position.x
		var y = r.position.y
		c.box(x+1,y+1,5,60,tint)
		c.middle(x+32,y+39,str(site.to+1),20,tint,true)
		c.label(x+61,y+38,site.title,21,c.ICE,true)
		c.chevron(Vector2(x+207,y+31),tint,.74)
		return
	var locked = site.to>=0 and not c.run.record.unlocked(site.to)
	var tint = c.RED if locked else GOLD if site.kind=="cache" else c.GREEN if site.kind=="witness" else c.AQUA
	var pulse = .5 if c.options.values.reduced_motion else .5+.5*sin(c.clock*3.0)
	match site.kind:
		"wreck":
			sprite(c,1,p,490,Color.WHITE if site.to==2 else Color("76dcff"))
			c.halo(p+Vector2(-147,0),96,Color(c.RED,.35+pulse*.24))
		"citadel":
			sprite(c,2,p,284)
		"cache","witness":
			c.halo(p,84,Color(tint,.4))
			c.draw_texture_rect_region(c.Textures.fetch(c.STRUCTURES),Rect2(p-Vector2(30,30),Vector2(60,60)),c.PADS[3 if site.kind=="cache" else 2][0])
		_:
			c.halo(p,122,Color(tint,.51))
			sprite(c,3,p,150 if site.kind=="gate" else 93)
	for i in 4:
		var angle = i*PI*.5
		c.draw_arc(p,36+pulse*6,angle-.46,angle+.46,15,tint,3,true)
	c.frame(r,Color("041122f5"),c.ICE if hot else tint)
	c.middle(r.get_center().x,r.position.y+24,("Locked  /  " if locked else "")+site.title,16,tint,true)

static func fight(c,d):
	var run = c.run
	for e in run.enemies:
		if not SCREEN.has_point(e.pos+d):
			continue
		var actor = e.duplicate()
		actor.pos += d
		c.enemy_art(actor,[2,3,5].find(run.map.area) if e.boss else 0,false)
		var p = actor.pos+Vector2.UP*(e.radius+17)
		var width = 124 if e.elite else 44
		c.meter(p.x-width*.5,p.y,width,float(e.hp)/e.max,GOLD if e.elite else c.RED,5)
		if e.elite:
			c.frame(Rect2(p-Vector2(102,33),Vector2(204,30)),c.INK,Color("745443"))
			c.middle(p.x,p.y-12,e.title,16,GOLD,true)
	for beam in run.beams:
		var a = beam.a+d
		var b = beam.b+d
		c.draw_line(a,b,Color("ff306967"),34 if beam.live else 9,true)
		c.draw_line(a,b,c.RED,19 if beam.live else 2,true)
		if beam.live:
			c.draw_line(a,b,c.ICE,6,true)
		else:
			for i in 8:
				var p = a.lerp(b,fposmod(i*.125-beam.time,.99))
				c.draw_circle(p,4,c.ORANGE)
	for b in run.rounds:
		if SCREEN.has_point(b.pos+d):
			var shot = b.duplicate()
			shot.pos += d
			shot.tail = b.tail.map(func(p):return p+d)
			c.round_art(shot,c.options.values.reduced_motion)
	for s in run.sparks:
		var f = s.time/s.life
		var p = s.pos+d
		if s.words!="":
			p.y -= 48*(1-f)
			c.middle(p.x+1,p.y+2,s.words,18,c.INK,true)
			c.middle(p.x,p.y,s.words,18,s.color,true)
		elif s.end!=null:
			c.draw_line(p,s.end+d,s.color,5,true)
		else:
			var r = s.r*(1-.7*f)
			c.draw_arc(p,r,0,TAU,40,Color(s.color,f),3,true)
			c.halo(p,r*1.55,Color(s.color,f*.77))
			if not c.options.values.reduced_motion:
				for j in 9:
					var v = Vector2.from_angle(j*2.87)*r
					c.draw_line(p+v*.75,p+v*1.2,Color(s.color,f),2,true)
	if run.record.enlisted():
		var p = run.wing+d
		var texture = c.Hull.LIVERY[[1,3,2][run.record.escort]]
		c.draw_set_transform(p,Vector2.UP.angle_to(run.wing_face))
		c.draw_texture_rect(c.Textures.fetch(texture),Rect2(-31,-31,62,62),false,Color("86ffdb"))
		c.draw_set_transform(Vector2.ZERO)
		c.meter(p.x-24,p.y+32,48,run.wing_hp/float(run.record.ROSTER[run.record.escort][3]),c.GREEN)

static func paint(c):
	var map = c.run.map
	var d = c.offset()
	background(c,map.area)
	if map.inside():
		deck(c,map.area,d)
	if map.area:
		c.draw_rect(Rect2(map.bounds.position+d,map.bounds.size),c.ORANGE,false,4)
	for site in map.sites:
		paint_site(c,site)
	var next = c.run.pos+d
	for coord in c.run.path:
		c.draw_dashed_line(next,coord+d,Color(c.AQUA,.5),1.6,10)
		next = coord+d
		c.draw_arc(next,13,0,TAU,28,c.AQUA,2,true)
	fight(c,d)
	var pos = c.run.pos+d
	if c.run.invincible>0 and map.area:
		c.ring(pos.x,pos.y,50,Color(c.AQUA,.81),2)
	c.ring(pos.x,pos.y,6,c.AQUA,2)
