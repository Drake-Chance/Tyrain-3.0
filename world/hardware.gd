extends RefCounted

const Mastery = preload("res://world/mastery.gd")
const Affix = preload("res://world/affixes.gd")
const Signature = preload("res://world/trophies.gd")
const Tune = preload("res://world/tuning.gd")
const Textures = preload("res://world/textures.gd")
const Bio = preload("res://world/biology.gd")
const Hull = preload("res://world/airframes.gd")
const Wings = preload("res://world/set_wings.gd")
const Bellwire = preload("res://ui/bellwire_art.gd")
const Pose = preload("res://world/kestrel.gd")
const ATLAS = ["res://assets/hardpoints.png","res://assets/powerplants.png","res://assets/engines.png","res://assets/artillery.png"]
# Each point lies in the same 336-unit drawing as the nozzle stations.
# Positive z is dorsal. Paired ports reflect across the longitudinal axis.
const SOCKETS = [
	[Vector3(48,-31,19),Vector3(88,37,11),Vector3(0,-101,14),Vector3(0,26,25),Vector3(33,55,20),Vector3(114,62,7),Vector3(23,117,17),Vector3(149,87,8)],
	[Vector3(43,-21,21),Vector3(78,51,15),Vector3(0,-107,13),Vector3(0,21,32),Vector3(37,58,23),Vector3(108,83,8),Vector3(22,118,22),Vector3(146,139,5)],
	[Vector3(94,-55,18),Vector3(140,-9,11),Vector3(0,-120,12),Vector3(0,-9,31),Vector3(53,-16,32),Vector3(62,48,31),Vector3(63,103,22),Vector3(127,84,11)],
	[Vector3(59,-45,20),Vector3(112,-23,10),Vector3(0,-124,10),Vector3(0,0,28),Vector3(89,8,14),Vector3(137,14,10),Vector3(49,55,19),Vector3(146,53,8)]
]
const SIZES = [Vector2(32,78),Vector2(37,64),Vector2(25,25),Vector2(39,39),Vector2(33,33),Vector2(48,68),Vector2(42,66),Vector2(23,32),Vector2(59,59),Vector2(59,59),Vector2(38,38)]
const PAINT_ORDER = [5,7,6,4,1,0,3,2,10,8,9]

const ROYAL = Color("ffc354")
const PRONGS = [Vector2(-.27,-.36),Vector2(-.12,-.23),Vector2(0,-.44),Vector2(.12,-.23),Vector2(.27,-.36)]
static func crown(c,p,d):
	var path = PackedVector2Array()
	for offset in PRONGS:
		path.append(p+d*offset)
	var width = maxf(.95,d.x*.053)
	c.draw_polyline(path,Color("371709"),width*2.35,true)
	c.draw_polyline(path,ROYAL,width,true)
	for i in [0,2,4]:
		c.draw_circle(path[i],width*1.52,Color("7d4011"))
		c.draw_circle(path[i],width,Color("fff8a0"))

static func tile(item):
	var column = 3 if Bio.alien(item) else item.model
	var row = item.slot%3
	var index = item.slot/3
	if item.slot==0 and column>2 and not Bio.alien(item):
		index = 3
		column -= 3
	if item.slot==9:
		row = 1
	return Vector3i(column,row,index)

static func sprite(canvas,item,rect,tint=Color.WHITE):
	var id = tile(item)
	var texture = Textures.fetch(ATLAS[id.z])
	if item.has("bellwire"):
		Bellwire.model(canvas,texture,rect,tint)
		return
	var size = Vector2(texture.get_size())/Vector2(4,2 if id.z==3 else 3)
	var crop = Rect2(Vector2(id.x,id.y)*size+Vector2(3,4),size-Vector2(6,8))
	canvas.draw_texture_rect_region(texture,rect,crop,tint)

static func port(id,index,side,frame=0):
	if index in [8,9]:
		return Vector2(-204 if index==8 else 204,99)
	if index==10:
		return Vector2(Pose.project(0,24,frame),[78,77,67,93][id])
	var point = SOCKETS[id][index]
	return Vector2(Pose.project(side*point.x,point.z,frame),point.y)

static func paired(index):
	return index in [0,1,4,5,6,7]

static func exhaust(jets,id):
	if not jets:
		return Color("8197bc")
	if jets.has("freight"):
		return Color("28ffc3")
	if Bio.alien(jets):
		return Bio.Strain.color(jets)
	return [Hull.PLUME[id],Color("ffb131"),Color("ff4838")][jets.model]

# The recovered parts retain the split coils of the Tithe Runner or the
# paired resonator from Crown Mint, visible in the bay and on the hull.
static func confiscated(c,item,p,size,t=0.0):
	var unit = minf(size.x,size.y)
	var w = maxf(.95,unit*.045)
	var dark = Color("071520")
	if item.slot==6:
		for sign_x in [-1,1]:
			var tip = p+Vector2(size.x*sign_x*.235,-size.y*.16)
			var rail = PackedVector2Array([tip,tip+size*Vector2(sign_x*.08,.11),tip+size*Vector2(sign_x*.04,.37)])
			c.draw_polyline(rail,dark,2.9*w,true)
			c.draw_polyline(rail,Color("25efb2"),w*1.5,true)
			c.draw_circle(rail[-1],w*1.3,Color("9bffe9"))
	else:
		var phase = t*1.35
		c.draw_circle(p,unit*.17,dark)
		c.draw_circle(p,unit*.117,Color("ffd992"))
		c.draw_circle(p,unit*.073,Color("ffffed"))
		for i in 3:
			var start = phase+i*TAU/3.
			c.draw_arc(p,unit*.29,start,start+1.48,14,dark,3.0*w,true)
			c.draw_arc(p,unit*.29,start,start+1.48,14,Color("ffc475"),1.65*w,true)
			c.draw_circle(p+Vector2.from_angle(start)*unit*.29,w,Color("fff0bd"))

static func paint(c,parts,id,center,scale_factor,frame,flight,selected=-1,t=0.0,guide=false,hide_supports=false,installation=null):
	Wings.paint(c,Wings.Sets.full(parts),SOCKETS[id][0],center,scale_factor,frame)
	var foreshortening = cos(frame*Pose.ANGLE)
	for index in [0,1,2,3,4,5,6,7,10]:
		if not Bio.alien(parts[index]):
			continue
		for side in [-1,1]:
			var a = port(id,index,side,frame)
			var b = port(id,[3,0,3,6,3,1,3,5,3,3,3][index],side,frame)
			if index==2:
				b = Vector2(Pose.project(side*24,21,frame),a.y+58)
			if index==10:
				b = port(id,6,side,frame)
			var start = center+a*scale_factor
			var end = center+b*scale_factor
			if installation and index in installation.transfers:
				end = start.lerp(end,smoothstep(.27,.78,installation.age(index)))
			vein(c,start,end,side,scale_factor,t,index,Bio.Strain.color(parts[index]))
	for index in PAINT_ORDER:
		if (flight and index>=8) or (hide_supports and index in [8,9]):
			continue
		var item = parts[index]
		if installation and index in installation.transfers and installation.age(index)<.08:
			continue
		if not item and not guide:
			continue
		var sides = [-1,1] if paired(index) else [1]
		for side in sides:
			var p = center+port(id,index,side,frame)*scale_factor
			var d = SIZES[index]*scale_factor
			d.x *= foreshortening
			if installation and index in installation.transfers:
				p = installation.approach(c,p,index,side)
			var selected_item = index==selected
			var living = Bio.alien(item)
			var tint = Bio.Strain.color(item) if living else c.AQUA
			if item:
				var rect = Rect2(p-d*.5,d)
				# Godot flips pixels in place for negative extents. Keep the
				# top-left fixed so the rear gun and left plate stay centered.
				var shadow = Rect2(rect.position-d*.025+Vector2(2.5,4.0)*scale_factor,d*1.05)
				if index==5:
					rect.size.x *= side
					shadow.size.x *= side
				if index==10:
					rect.size.y *= -1
					shadow.size.y *= -1
				sprite(c,item,shadow,Color("010412cd"))
				var lit = 1.0+.14*sin(t*4+index) if living else 1.0
				if selected_item:
					lit += .2
				var casing = Color("ffdf9d") if item.has("relic") else Color.WHITE
				if item.has("strain"):
					Bio.Strain.fin(c,item,p,d)
					casing = Bio.Strain.FINISH[item.strain]
				sprite(c,item,rect,casing*Color(lit,lit,lit))
				if item.has("freight"):
					confiscated(c,item,p,d,t)
				if item.has("razor"):
					Bio.Razor.fangs(c,p,d)
				if item.has("crown"):
					crown(c,p,d)
				if living and item.has("relic"):
					for sign_x in [-1,1]:
						var root = p+Vector2(sign_x*d.x*.26,d.y*.17)
						var barb = p+Vector2(sign_x*d.x*.59,-d.y*.18)
						var width = maxf(1.1,scale_factor*2.1)
						c.draw_line(root,barb,c.INK,width*2.25,true)
						c.draw_line(root,barb,Color("ffd67c"),width,true)
						c.draw_circle(barb,width,Bio.BIO)
				if item.has("vault"):
					var jewel = [Color("55ffe1"),Color("ff944a"),Color("fd92ff")][item.vault]
					var radius = maxf(1.2,d.x*.095)
					for s in [-1,1]:
						var gem = p+Vector2(s*d.x*.43,d.y*.06)
						c.draw_circle(gem,radius*1.65,c.INK)
						c.draw_circle(gem,radius,jewel)
						c.draw_circle(gem,radius*.40,c.ICE)
				if item.has("affix") and not flight:
					Affix.emblem(c,item,p+Vector2(-.29*d.x,-.11*d.y),maxf(4.2,6*scale_factor))
				if item.has("mastery"):
					var side_color = Mastery.TINT[item.mastery]
					for wing in [-1,1]:
						var source = p+Vector2(wing*d.x*.28,d.y*.12)
						var end = p+Vector2(wing*d.x*.49,d.y*(.39 if item.mastery==0 else -.20))
						c.draw_line(source,end,c.INK,maxf(1.8,4.8*scale_factor),true)
						c.draw_line(source,end,side_color,maxf(1,2.4*scale_factor),true)
				if item.has("signature"):
					Signature.emblem(c,item,p,d.x*1.30)
				if item.has("tune"):
					var tip = p+Vector2(d.x*.24,d.y*.13)
					Tune.facets(c,item,tip,maxf(1.25,4*scale_factor),flight)
				if item.level>=4 and not flight:
					var tier = 1+(item.level-4)/3
					for pip in tier:
						var tip = p+Vector2(-d.x*.29,d.y*.17-pip*4.2*scale_factor)
						c.draw_line(tip,tip+Vector2(4,-1)*scale_factor,c.INK,4*scale_factor)
						c.draw_line(tip,tip+Vector2(4,-1)*scale_factor,Color("ffe3ab"),2*scale_factor)
				if item.has("chip") or item.has("relic") or living or item.tier>0:
					var lamp_color = tint if living else Color("ffbd62") if item.has("relic") else [c.STEEL,Color("5acfff"),Color("c18fff"),c.ORANGE][item.tier]
					if item.has("affix"):
						lamp_color = Affix.COLORS[item.affix]
					if item.has("chip"):
						lamp_color = [Color("ff864f"),Color("46bcff"),Color("ce82ff"),Color("67ef9d")][item.chip]
					var lamp = p+Vector2(0,d.y*(.28 if index in [0,1] else -.27))
					c.draw_circle(lamp,2.5*scale_factor,c.INK)
					c.draw_circle(lamp,1.75*scale_factor,lamp_color)
			if selected_item:
				var radius = minf(d.x,d.y)*.58+5
				for k in 4:
					var a = k*PI*.5+.27
					c.draw_arc(p,radius,a,a+1.03,11,c.INK,4.0,true)
					c.draw_arc(p,radius,a,a+1.03,11,tint,2.0,true)

static func skin(parts):
	var count = 0
	for part in parts:
		count += int(Bio.alien(part))
	var pigment = Color("86609f")
	if count:
		for n in [1,2]:
			pigment = pigment.lerp(Bio.Strain.TINT[n],.65*Bio.Strain.count(parts,n)/count)
	return Color.WHITE.lerp(pigment,clampf((count-1)*.145,0,.91))

# Draw branching veins from each living part to the nearest fuselage rib.
# Endpoints follow the same wing and dorsal projection as the mount itself.
static func vein(c,a,b,side,scale_factor,t,index,tint):
	var path = PackedVector2Array()
	var normal = a.direction_to(b).orthogonal()*side*scale_factor
	var length = a.distance_to(b)
	if length<3:
		return
	for j in 10:
		var f = j/9.0
		var wave = sin(f*PI*2+index*.73)*5+sin(f*PI*5+t*.71)*2.0
		path.append(a.lerp(b,f)+normal*sin(f*PI)*wave)
	c.draw_polyline(path,Color("140f19ec"),5.5*scale_factor,true)
	c.draw_polyline(path,tint.darkened(.35),2*scale_factor,true)
	if scale_factor>.5:
		for j in [3,6]:
			var root = path[j]
			var tip = root+(b-a)*.17+normal*(9 if j==3 else -7)
			c.draw_line(root,tip,Color("171528da"),3*scale_factor,true)
			c.draw_line(root,tip,tint.darkened(.15),1.15*scale_factor,true)
		var k = fposmod(t*1.25+index*.7,1.0)*8.99
		var p = path[int(k)].lerp(path[int(k)+1],fmod(k,1.0))
		c.draw_circle(p,2.45*scale_factor,tint.lightened(.4))

# A paired light bar wraps the canopy. Project both ends onto the same
# bank pose as the hull, leaving the collision marker visible down the center.
static func core(c,index,id,center,k,frame):
	if index<0:
		return
	var color = preload("res://world/rivals.gd").COLORS[index]
	for side in [-1,1]:
		var length = 3 if index in [0,3] else 2
		var edge = [14,16,24,20][id]
		var y = [-48,-58,-67,-51][id]
		for i in length:
			var offset = (i-(length-1)*.5)*9
			var a = Vector2(Pose.project(side*edge,28,frame),y+offset)
			var b = Vector2(Pose.project(side*(edge+13+3*i),21,frame),y+offset+[3,-11,11,-2,-6,6][index])
			c.draw_line(center+a*k,center+b*k,c.INK,maxf(2.1,k*7),true)
			c.draw_line(center+a*k,center+b*k,color,maxf(1,k*4),true)
			c.draw_circle(center+b*k,k*1.7,c.ICE)
