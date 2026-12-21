extends RefCounted

const DROP = Color("ffc059")
const RISE = Color("82e8ff")
const Ash = preload("res://world/ash.gd")
const INK = Color("060f1e")
const IRON = Color("293746")
const BRASS = Color("a48157")
const BOX = Vector2(224,56)
const LABEL_Y = 118
const CAGE = Rect2(-69,-65,138,130)
const BEVEL = 15

static func handles(c,site):
	return site.kind=="lift" or (site.kind=="exit" and c.run.map.area==Ash.ZONE)

static func contains(point):
	# The upper right and lower left corners are bevels on the deck.
	return CAGE.has_point(point) and absf(point.x-point.y)<=CAGE.end.x+CAGE.end.y-BEVEL

static func icon(c,p,r,tint,up=false):
	var axis = Vector2.UP if up else Vector2.DOWN
	var side = Vector2.RIGHT
	c.draw_polyline(PackedVector2Array([p+(side*-.91-axis*.8)*r,p+(side*-.91+axis*.91)*r,
		p+(side*.91+axis*.91)*r,p+(side*.91-axis*.8)*r]),tint,maxf(1.4,r*.16),true)
	for line in [-.46,.12]:
		var a = p+axis*line*r
		c.draw_polyline(PackedVector2Array([a-side*.52*r-axis*.27*r,a+axis*.19*r,
			a+side*.52*r-axis*.27*r]),tint,maxf(1.4,r*.18),true)

static func site_rect(c,p):
	# The foundry arrival call occupies the lower left of the screen.
	# Keep its upbound label above the hatch and off the pilot.
	var direction = -1 if c.run.map.area==Ash.ZONE else 1
	var r = Rect2(p+Vector2(0,LABEL_Y*direction)-BOX*.5,BOX)
	var flipped = Rect2(r.position-Vector2(0,LABEL_Y*direction*2),BOX)
	if r.grow(46).has_point(c.run.pos+c.offset()):
		return flipped
	if direction<0 and (r.position.y<90 or (r.end.x>1152 and r.position.y<238)):
		return flipped
	if direction>0 and (r.end.y>798 or (c.radio.left>0 and r.intersects(c.radio.LINK))):
		return flipped
	return r

static func cage(c,p,t,tint,up,hot):
	# A deep square elevator well with moving cable chains. The return
	# platform runs in the opposite direction to the shaft above.
	c.halo(p,157,Color(tint,.54 if hot else .31))
	var deck = c.Textures.fetch(c.View.Deck.DECK)
	var ratio = deck.get_width()/1402.
	c.draw_set_transform(p)
	var base = CAGE
	c.cut_panel(Rect2(base.position+Vector2(7,11),base.size),Color("030916dc"),BEVEL)
	c.cut_panel(base.grow(3),INK,BEVEL)
	c.cut_panel(base,BRASS,BEVEL)
	c.cut_panel(base.grow(-2),IRON,13)
	c.draw_texture_rect_region(deck,base.grow(-8),Rect2(Vector2(17,6)*ratio,Vector2(329,319)*ratio))
	for side in [-1,1]:
		var x = side*63
		c.box(x-6,-46,12,92,INK)
		c.box(x-3,-46,6,92,BRASS)
		for j in 5:
			var y = fposmod(17.*j+t*23,85.)
			if up:
				y = 85.-y
			c.box(x-5,y-44,10,4,Color("afb0a7"))
			c.box(x-5,y-40,10,2,IRON)
		c.box(-37,x-2,74,4,INK)
		for j in 7:
			var start = -32+10*j
			c.draw_line(Vector2(start,x+2),Vector2(start+4,x-2),tint,4,true)
	c.frame(Rect2(-52,-55,104,110),INK,Color("9ca5ab"))
	c.halo(Vector2.ZERO,67,Color(tint,.46 if hot else .28))
	for i in 4:
		var travel = fposmod(i*.25+t*.44,1.)
		if up:
			travel = 1.-travel
		var r = 20+travel*28
		var ink = Color(tint,.14+.32*sin(travel*PI))
		c.draw_rect(Rect2(-r,-r,r*2,r*2),ink,false,1.8)
	for side in [-1,1]:
		for top in [-1,1]:
			var socket = Vector2(side*51,top*49)
			c.box(socket.x-6,socket.y-12,12,24,INK)
			c.box(socket.x-5,socket.y-11,10,22,IRON)
			c.box(socket.x-3,socket.y-8,6,16,tint)
			c.halo(socket,24,Color(tint,.72 if hot else .48))
	icon(c,Vector2.ZERO,22,c.ICE if hot else tint,up)
	c.draw_set_transform(Vector2.ZERO)

static func paint(c,site,p,r,hot):
	var up = site.to!=Ash.ZONE
	var tint = RISE if up else DROP
	var t = .0 if c.options.values.reduced_motion else c.clock
	cage(c,p,t,tint,up,hot)
	var center = r.get_center()
	var axis = signf(center.y-p.y)
	c.draw_line(p+Vector2(0,axis*69),center,Color(tint,.65),1.8,true)
	c.cut_panel(r.grow(3),INK,6)
	c.cut_panel(r,c.ICE if hot else tint,6)
	c.cut_panel(r.grow(-1.6),Color("19324a") if hot else Color("071526f7"),6)
	var x = r.position.x
	icon(c,Vector2(x+27,center.y),13,tint,up)
	var cleared = Ash.won(c.run.record)
	var line = "RETURN LIFT" if up else "FREIGHT LIFT"
	if cleared:
		line += "   /   CLEAR"
	c.caption(x+52,center.y-6,line,15,tint)
	c.label(x+52,center.y+18,site.title,19,c.ICE,true)
	if hot:
		c.chevron(Vector2(r.end.x-15,center.y),tint,.66)
