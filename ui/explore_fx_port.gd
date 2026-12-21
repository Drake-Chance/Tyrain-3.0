extends RefCounted

const Freight = preload("res://world/convoy.gd")
const Bays = preload("res://ui/port_bays.gd")
const WingArt = Bays.WingArt
const Traffic = preload("res://ui/port_traffic.gd")
const PortSky = preload("res://ui/port_sky.gd")
const Hardware = preload("res://ui/port_hardware.gd")
const Memories = preload("res://ui/port_memories.gd")
const WING_BAY = Bays.WING_BAY
const SERVICE = ["STORE   /   SELL","PARTS SHOP","BLIND LOTS","HIRE A WING","LAUNCH","INTEL   /   MAP"]
const COLORS = [Color("60e1ff"),Color("ffce70"),Color("d595ff"),Color("60edb9"),Color("ffb856"),Color("a1caff")]

static func art_paths(c):
	var images = [Freight.ART,PortSky.WORLD,Hardware.TOOLS,c.STRUCTURES]
	if Memories.specimen(c.gear.arcade):
		images.append(Memories.Hive.Swarm)
	return images

static func berth(c,site):
	var out = Vector2(signf(site.pos.x)*78,signf(site.pos.y)*32)
	var size = Vector2(282,72) if site.to==4 else Vector2(244,68)
	return Rect2(site.pos+c.offset()+out-size*.5,size)

static func memorial(c,p):
	var record = c.run.record
	if record.fallen:
		for i in record.ROSTER.size():
			if Bays.plaque(record,i).has_point(p-c.CENTER):
				return i
	return -1

static func focus(c,p):
	return WING_BAY.has_point(p-c.CENTER) or memorial(c,p)>=0

static func hovering(c):
	return c.hud.panel=="" and not c.controller and focus(c,c.get_local_mouse_position())

static func cradle(c,site,p):
	return site.to<4 and p.distance_to(c.CENTER+Hardware.anchor(site))<40

static func lit(c,site):
	if c.run.pos.distance_to(site.pos)<=c.Sector.RADIUS:
		return true
	if c.hud.panel!="" or c.controller:
		return false
	var cursor = c.get_local_mouse_position()
	return berth(c,site).has_point(cursor) or cursor.distance_to(site.pos+c.CENTER)<52 \
		or cradle(c,site,cursor) or (site.to==3 and focus(c,cursor))

static func launch_lane(c,p,t,ready):
	var tint = COLORS[4].lightened(.36) if ready else COLORS[4]
	# Smooth fades at both ends of the runway. The route remains marked
	# when directional motion is disabled.
	for n in 4:
		var k = fposmod(t*.32+(n+.5)*.25,1.)
		var v = p-Vector2(0,82+157*k)
		var amount = sqrt(sin(k*PI))
		var width = 13 if ready else 11
		var edge = PackedVector2Array([v+Vector2(-width,7),v,v+Vector2(width,7)])
		c.halo(v,42,Color(tint,amount*(.57 if ready else .36)))
		c.draw_polyline(edge,Color(c.INK,amount),6,true)
		c.draw_polyline(edge,Color(tint,amount),3.2 if ready else 2.7,true)

static func dock(c,t):
	var p = c.CENTER
	PortSky.paint(c,t)
	Traffic.flyby(c,t)
	c.halo(p,546,Color("50baff6c"))
	c.draw_arc(p,335,0,TAU,152,Color(c.AQUA,.3),1.7,true)
	c.View.sprite(c,0,p,707,Color("a8b9d3"))
	Traffic.lanes(c,t)
	Memories.paint(c,t)
	var wave = Hardware.reception(c)
	for site in c.run.map.sites:
		var active = lit(c,site)
		Hardware.link(c,p,site,COLORS[site.to],t,active,wave)
		if site.to==4:
			launch_lane(c,p,t,active)
	# The center of the docking hub is a landing pad, behind the player.
	c.draw_circle(p,55,Color("091934b0"),true,-1,true)
	for i in 8:
		var a = i*PI*.25
		c.draw_arc(p,55,a+.11,a+.68,14,Color(c.AQUA,.5+.5*wave),2+2*wave,true)
	if wave>0:
		c.halo(p,96,Color(c.GREEN,.32*wave))
	Bays.rescue(c,t)

static func hangars(c,t):
	var hot = hovering(c)
	Bays.wing(c,t,hot,memorial(c,c.get_local_mouse_position()) if hot else -1)

static func glyph(c,p,index,ink):
	c.draw_set_transform(p)
	match index:
		0:
			c.draw_polyline(PackedVector2Array([Vector2(0,-17),Vector2(16,-9),Vector2(16,9),Vector2(0,17),
				Vector2(-16,9),Vector2(-16,-9),Vector2(0,-17)]),ink,2.3,true)
			for x in [-1,1]:
				c.line(16*x,-9,0,-1,ink,2.3)
			c.line(0,-1,0,17,ink,2.3)
			c.line(-8,-13,8,-5,ink,3.5)
		1:
			c.poly([7,-16,-1,-12,-2,-4,-15,9,-15,14,-10,17,3,3,11,2,16,-6,8,-4,5,-7],ink)
			c.draw_circle(Vector2(-10,11),1.7,c.INK)
		2:
			c.draw_rect(Rect2(-14,-14,28,28),ink,false,2.4,true)
			for x in [-7,7]:
				for y in [-7,7]:
					c.draw_circle(Vector2(x,y),2.4,ink,true,-1,true)
			c.draw_circle(Vector2.ZERO,2.4,ink,true,-1,true)
		3:
			for x in [-1,1]:
				c.poly([x*7,-2,x*13,-7,x*20,10,x*12,7,x*8,8],ink)
			c.poly([0,-19,-7,6,0,3,7,6],ink)
			c.line(-9,11,0,16,ink,2.7)
			c.line(9,11,0,16,ink,2.7)
		4:
			c.poly([0,-21,-16,10,0,4,16,10],ink)
			for side in [-1,1]:
				c.line(0,10,side*12,15,ink,3)
				c.line(0,16,side*8,19,ink,2)
		5:
			c.draw_polyline(PackedVector2Array([Vector2(-13,-16),Vector2(4,-16),Vector2(13,-7),
				Vector2(13,16),Vector2(-13,16),Vector2(-13,-16)]),ink,2.3,true)
			c.line(-7,-8,1,-8,ink,2.4)
			for y in [0,7]:
				c.line(-7,y,7,y,ink,2.4)
	c.draw_set_transform(Vector2.ZERO)

static func service(c,site,r):
	var hot = lit(c,site)
	var index = site.to
	var primary = index==4
	var tint = COLORS[index]
	var ink = c.INK if primary else tint
	var p = r.get_center()
	var x = r.position.x
	var y = r.position.y
	if hot or primary:
		c.halo(p,172,Color(tint,.36))
	c.cut_panel(r.grow(3),Color("020816db"))
	c.cut_panel(r,c.ICE if hot else tint)
	var base = tint.lightened(.38) if primary and hot else tint if primary else Color("163347") if hot else Color("06121ffb")
	c.cut_panel(r.grow(-1.5),base)
	c.box(x+2,y+2,58,r.size.y-14,Color(ink,.084))
	c.line(x+61,y+9,x+61,r.end.y-9,Color(ink,.33),1)
	glyph(c,Vector2(x+31,p.y),index,ink)
	var text = SERVICE[index]
	if primary and not c.run.record.seen(1):
		text = "LAUNCH   /   PICKET DRIFT"
	if index==3:
		if c.run.record.escort>=0:
			text = "CREW ROSTER"
		elif c.run.record.fallen==7:
			text = "ROLL OF HONOR"
	c.caption(x+74,p.y-5,text,16,ink)
	c.label(x+73,p.y+20,site.title,22 if primary else 20,ink if primary else c.ICE,true)
	var key = Vector2(r.end.x-25,p.y)
	if hot or c.controller:
		c.chevron(key,ink)
	else:
		c.frame(Rect2(key-Vector2(12,14),Vector2(24,28)),Color(ink,.09),Color(ink,.33))
		c.middle(key.x,key.y+6,str(index+1),16,ink,true)
