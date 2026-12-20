extends "res://world/ordnance.gd"

var wear = preload("res://world/battle_damage.gd").new()
var options = preload("res://ui/options.gd").new()
const Frontier = preload("res://world/frontier.gd")
const WORLDS = ["res://assets/orbit.webp","res://assets/fault.webp","res://assets/city.webp"]
const ACCENTS = [Color("51caff"),Color("fca74c"),Color("3df7d0")]

func draw_world(zone,time,p):
	var height = 2256
	var scroll = fposmod(time*[42,84,107][zone],height)
	var x = -32+(720-p.x)*.042
	for i in [-1,0]:
		draw_texture_rect(Textures.fetch(WORLDS[zone]),Rect2(x,scroll+i*height,1504,height),false)
	# Faster structures and debris move independently of the terrain.
	var near_scroll = time*(141+zone*25)
	for i in 16:
		var j = (i*317)%16
		var y = fposmod(i*278+near_scroll,4448)-370
		if y < -310 or y > 1230:
			continue
		var side = 1 if i%2==0 else -1
		var pos = Vector2(720+side*(527+158*cos(i*7.6))+(720-p.x)*.12,y)
		var size = .45+fmod(j*.41,.8)
		if zone==1 or (zone==0 and i%3!=0):
			rock(pos,size,time*.09*side+i,zone)
		else:
			outpost(pos,size,side,zone,time)
	for i in 134:
		var speed = 86+i%7*33
		var point = Vector2(fposmod(i*283+(720-p.x)*speed*.0003,1440), fposmod(i*157+time*speed,900))
		var tint = ACCENTS[zone].lightened(.48) if i%5==0 else ACCENTS[zone]
		draw_line(point,point+Vector2(0,1+i%5),Color(tint,.45),1.1)
		if i%9==0:
			halo(point,6,Color(tint,.65))

const SCENERY = "res://assets/scenery.png"

func rock(pos,k,rotation,zone):
	draw_set_transform(pos,rotation,Vector2.ONE*k)
	var region = Rect2(19,35,559,530) if zone==0 else Rect2(19,619,577,572)
	draw_texture_rect_region(Textures.fetch(SCENERY),Rect2(-108,-106,216,212),region,Color(.55,.61,.73))
	draw_set_transform(Vector2.ZERO)

func outpost(pos,k,side,zone,time):
	var scale_factor = k*(1.0 if zone==0 else .84)
	draw_set_transform(pos,side*(.22+time*.028) if zone==0 else 0.0,Vector2.ONE*scale_factor)
	var region = Rect2(639,16,599,548) if zone==0 else Rect2(645,572,593,647)
	var square = Rect2(-188,-172,376,344) if zone==0 else Rect2(-182,-199,364,398)
	draw_texture_rect_region(Textures.fetch(SCENERY),square,region,Color(.49,.55,.68))
	if zone==0:
		halo(Vector2.ZERO,52+12*sin(time*3),Color(AQUA,.53))
	draw_set_transform(Vector2.ZERO)

const TERRAIN = ["res://assets/delta.png","res://assets/smelter.png","res://assets/canals.png"]
const LANDMARKS = ["res://assets/wreck.png","res://assets/plant.png","res://assets/span.png"]
const SMOG = [Color("b3dff0"),Color("a17d77"),Color("5e84ae")]
const LAND = [Color(.65,.70,.76),Color(.7,.67,.71),Color(.72,.74,.82)]

var flyover = preload("res://world/flyover.gd").new()

func draw_surface(field):
	var zone = field.sector
	var edge = 205.0
	var tint = LAND[zone]
	for plane in field.planes:
		if plane.y>1000 or plane.y+field.HEIGHT< -160:
			continue
		var texture = LANDMARKS[zone] if plane.get("campaign",false) else TERRAIN[zone]
		if plane.has("planet"):
			texture = Frontier.MAPS[plane.planet]
			tint = [Color(.47,.6,.70),Color(.72,.62,.57),Color(.63,.6,.72),Color(.7,.7,.79)][plane.planet]
		texture = Textures.fetch(texture)
		var size = Vector2(texture.get_size())
		var y = floor(plane.y)
		draw_set_transform(Vector2(1440 if plane.flip else 0,y),0,Vector2(-1 if plane.flip else 1,1))
		var cut = edge/field.HEIGHT*size.y
		draw_texture_rect_region(texture,Rect2(0,edge,1440,field.HEIGHT-edge*2),Rect2(0,cut,size.x,size.y-cut*2),tint)
		# Dissolve between the high and low altitude art at the cloud deck.
		var band = edge/41
		for dir in [0,1]:
			var boundary = dir*field.HEIGHT
			if y+boundary>1240 or y+boundary< -320:
				continue
			# Internal seams meet over water or bedrock. Only dissolve at the
			# outside edges of the continuous landscape.
			var outside = plane.first if dir==1 else plane.last
			if not outside:
				box(0,boundary-edge if dir==1 else boundary,1440,edge,[Color("022b34"),Color("13161e"),Color("081322")][zone])
			for i in 41:
				var local = boundary+i*band if dir==0 else boundary-(i+1)*band
				var f = smoothstep(0.0,.93,(i+.5)/41.0)
				draw_texture_rect_region(texture,Rect2(0,local,1440,band),Rect2(0,local*size.y/field.HEIGHT,size.x,band*size.y/field.HEIGHT),Color(tint,f))
			if not outside and plane.get("planet",-1)==1:
				# Preserve the two running rails across joins in the canyon.
				var top = boundary-edge if dir==1 else boundary
				var source = Rect2(size.x*.462,top*size.y/field.HEIGHT,size.x*.076,cut)
				draw_texture_rect_region(texture,Rect2(665.28,top,109.44,edge),source,tint)
			# The next plane paints over the first half of the seam. Draw the
			# mist on its lower edge so both halves share a single cloud layer.
			if not outside and dir==0:
				continue
			for i in 42:
				var p = Vector2(i*37-32+sin(field.clock*.45+i)*47,boundary+sin(i*2.3)*86)
				halo(p,170+(i%7)*23,Color(SMOG[zone],.21))
		flyover.paint(self,plane,zone,field.clock,y)
		draw_set_transform(Vector2.ZERO)
		for site in plane.sites:
			if site.pos.y>990 or site.pos.y< -100:
				continue
			if site.has("convoy") and site.hp>0:
				field.convoy.draw(self,site,field.clock)
			elif site.kind=="coil" and site.hp>0:
				Frontier.art(self,site)
			else:
				draw_site(site,field)

const FLEET = "res://assets/fleet.png"
# Each ship pivots around the engine core. Coordinates are in atlas pixels.
const FIGHTERS = {
	"dart":[Rect2(58,6,315,348),Vector2(216,178),58,Color("ff4353")],
	"weaver":[Rect2(414,31,426,294),Vector2(626,189),73,Color("ff3573")],
	"dive":[Rect2(917,5,256,350),Vector2(1043,180),45,Color("ffc134")],
	"heavy":[Rect2(50,380,330,283),Vector2(217,521),100,Color("ff7929")],
	"rail":[Rect2(423,366,404,341),Vector2(626,515),94,Color("d654ff")],
	"ace":[Rect2(850,360,390,326),Vector2(1046,527),152,Color("ff4158")]
}
const CARRIERS = [
	[Rect2(0,708,422,509),Vector2(215,927),257,Color("ff2534")],
	[Rect2(426,712,399,514),Vector2(629,937),247,Color("ff6814")],
	[Rect2(835,705,419,524),Vector2(1048,909),244,Color("eb33ff")]
]

func enemy_art(e,zone,flight_details=true):
	var texture = Textures.fetch(Frontier.FLEET if e.has("planet") else FLEET)
	var design = Frontier.ARMADA[e.planet] if e.has("planet") else CARRIERS[zone] if e.boss else FIGHTERS[e.kind]
	var region = design[0]
	var center = design[1]
	var scale_factor = design[2]/region.size.x
	var color = design[3]
	var p = e.pos
	var radius = e.radius
	var dest = Rect2((region.position-center)*scale_factor,region.size*scale_factor)
	var angle = e.tilt*(.31 if e.elite else 1)
	var thrust = 1.0+.16*sin(clock*25+p.x*.03)
	var damaged = e.flash>0 and not options.values.low_flash
	halo(p,radius*1.85,Color(color,.32))
	draw_set_transform(p+Vector2(9,13),angle)
	draw_texture_rect_region(texture,dest,region,Color("01020a98"))
	draw_set_transform(p,angle)
	if not e.elite:
		var width = 5 if e.kind=="dive" else 8
		for d in [-1,1]:
			var exhaust = Vector2(radius*d*.44,-radius*.64)
			var length = radius*(2.6 if e.kind=="dive" and e.locked else .91)*thrust
			draw_line(exhaust,exhaust+Vector2.UP*length,Color(color,.61),width,true)
			draw_line(exhaust,exhaust+Vector2.UP*length*.84,Color(ICE,.82),width*.4,true)
			halo(exhaust,radius,Color(color,.68))
	draw_texture_rect_region(texture,dest,region,Color(2.3,2.3,2.3) if damaged else Color.WHITE)
	var firing = clampf(1-e.cd/.45,0,1)
	var light = radius*(.55+firing*.64)
	halo(Vector2.ZERO,light,Color(color,.64))
	draw_circle(Vector2.ZERO,1.9+firing*radius*.13,Color(ICE,.84))
	if e.elite:
		var enraged = e.hp<e.max*.5
		var r = radius*(.33 if e.boss else .29)
		var c = ORANGE if enraged else color
		for i in 4:
			var start = i*PI*.5+clock*(2.4 if enraged else 1.15)
			draw_arc(Vector2.ZERO,r,start,start+1.08,10,Color(c,.83),2,true)
		halo(Vector2.ZERO,r*1.36,Color(c,.44+firing*.3))
		draw_circle(Vector2.ZERO,r*.24*thrust,ICE)
		if e.boss:
			for d in [-1,1]:
				halo(Vector2(d*88,-5),17+firing*21,Color(c,.9))
	if damaged:
		halo(Vector2.ZERO,radius*.95,Color(ICE,.68))
	draw_set_transform(Vector2.ZERO)
	if not flight_details:
		return
	if e.elite:
		wear.hostile(self,e,angle)
	if e.kind=="dive" and not e.locked and p.y>=192:
		ring(p.x,p.y,24+e.cd*26,ORANGE,2)
	if e.hp<e.max and not e.elite and not e.get("marked",false):
		box(p.x-radius,p.y-radius-14,radius*2,4,INK)
		box(p.x-radius,p.y-radius-14,radius*2*e.hp/e.max,4,color)

func beam_art(beam):
	var start = beam.owner.pos
	var x = beam.x
	var y = start.y+18
	var armed = beam.time<=0
	var tint = RED if not armed else Color("ff3b85")
	line(start.x,start.y,x,y,Color(tint,.65),2)
	var wide = 26 if armed else 2
	box(x-16,y,32,900-y,Color(tint,.42 if armed else .09))
	line(x,y,x,900,tint,wide)
	if armed:
		line(x,y,x,900,ICE,8)
	else:
		for n in 21:
			var a = y+42*n+fmod(clock*86,42)
			line(x-10,a-8,x,a,tint,2)
			line(x+10,a-8,x,a,tint,2)
	halo(Vector2(x,y),36,tint)

const STRUCTURES = "res://assets/structures.png"
const PADS = [
	[Rect2(85,67,482,483),Vector2(327,308),86,AQUA],
	[Rect2(705,55,466,570),Vector2(940,283),94,RED],
	[Rect2(76,643,490,553),Vector2(322,904),89,Color("ffca58")],
	[Rect2(657,658,559,529),Vector2(936,919),73,ORANGE]
]

func draw_site(site,field):
	var sprite = PADS[maxi(0,field.KEYS.find(site.kind))]
	var source = sprite[0]
	var k = sprite[2]/source.size.x
	var dest = Rect2((source.position-sprite[1])*k,source.size*k)
	var p = site.pos
	var c = field.AMBER if site.objective else sprite[3]
	if site.hp<=0:
		halo(p,100,Color("0c0707e8"))
		draw_circle(p,site.radius,Color("23150ccf"))
		for i in 15:
			var point = p+Vector2.from_angle(9.7*i)*site.radius*(.51+.6*sin(1.7*i))
			draw_circle(point,6+i%8,Color("17131a"))
			var heat = .56+.36*sin(field.clock*6+i)
			halo(point,8+i,Color(ORANGE,heat))
			draw_circle(point,2,Color("ffad3a",heat))
		for i in 4:
			var t = fposmod(field.clock+i*.44,1.76)
			halo(p-Vector2(22*t,48*t),31+t*36,Color("2f2c31",.76-t*.4))
		return
	var angle = site.aim if site.kind=="gun" else 0
	draw_set_transform(p+Vector2(7,12),angle)
	draw_texture_rect_region(Textures.fetch(STRUCTURES),dest,source,Color("05060cd5"))
	draw_set_transform(p,angle)
	draw_texture_rect_region(Textures.fetch(STRUCTURES),dest,source,Color(2.5,2.5,2.5) if site.flash>0 and not options.values.low_flash else Color.WHITE)
	if site.kind=="gun" and site.cd<=.42 and p.y<620:
		for x in [-10,10]:
			halo(Vector2(x,62),23,c)
			draw_circle(Vector2(x,63),3,ICE)
	if site.kind=="relay":
		var t = fposmod(field.clock,1.45)/1.45
		ring(0,-5,36+t*54,Color(c,1-t),2)
		halo(Vector2(0,-7),29,c)
	draw_set_transform(Vector2.ZERO)
	var size = site.radius+14+2*sin(field.clock*6)
	if site.objective or site.kind!="fuel":
		for d in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
			var tip = p+d*size
			var points = PackedVector2Array([tip-Vector2(13*d.x,0),tip,tip-Vector2(0,13*d.y)])
			draw_polyline(points,INK,5,true)
			draw_polyline(points,c,3,true)
	if site.objective:
		cut_panel(Rect2(p.x-36,p.y-size-32,72,23),INK,5)
		middle(p.x,p.y-size-15,"TARGET",13,c,true)
	if site.hp<site.max:
		meter(p.x-35,p.y+size+4,70,float(site.hp)/site.max,c,5)
