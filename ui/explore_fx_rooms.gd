extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const SMELTER = "res://assets/smelter.png"
const FARM = "res://assets/frontier/nacre.png"
const PITS = {Sector.CINDER:SMELTER,Sector.MERCY:FARM,Sector.COURT:"res://assets/city.webp"}
const VISIBLE = Rect2(-10,-10,1460,920)
const BRASS = Color("f2bb68")
const MINT = Color("62ffd2")
const DEEP = Color("050b14")
const LAB_WINDOW = Rect2(-171,-44,342,88)
const CASING = Rect2(-182,-55,364,110)
# Local x, y, facing and scale. The long bays hug the outer hull. Recess
# everything else into corners to keep both axes of a hatch visually open.
const NW = Vector4(-225,-169,-.59,.74)
const NE = Vector4(225,-169,.59,.74)
const SW = Vector4(-225,169,.59,.74)
const SE = Vector4(225,169,-.59,.74)
const TOP = Vector4(0,-221,0,1.0)
const BOTTOM = Vector4(0,221,0,1.0)
const LEFT = Vector4(-282,0,-PI*.5,1.1)
const RIGHT = Vector4(282,0,PI*.5,1.1)
const ROOMS = {
	Sector.CINDER:[
		["DEPOT","freight",TOP,"freight",SW],["HOOK","freight",NW,"mill",SE],["CRUSHER","mill",TOP,"melt",SE],
		["FEED","melt",TOP,"mill",SW],["VAULT","mill",RIGHT,"freight",NW],
		["INTAKE","freight",NE,"melt",SW],["FUEL","melt",NE,"freight",SW],["FOUNDRY","melt",NW,"melt",SE],
		["CORE","mill",SW,"mill",NE],["BRIDGE","mill",NW,"melt",RIGHT],
		["LOCKUP","mill",LEFT,"freight",SE],["HOLD","freight",BOTTOM,"freight",NE],["TURBINE","mill",NW,"mill",SE],
		["STOCK","freight",BOTTOM,"mill",NW],["EXHAUST","mill",RIGHT,"melt",SW]
	],
	Sector.MERCY:[
		["STORES","bay",TOP,"lab",SW],["SICKBAY","bay",NE,"bay",SW],["ISOLATION","lab",NW,"tank",SE],
		["CLINIC","lab",TOP,"bay",SE],["COOLANT","tank",NW,"tank",RIGHT],
		["TRIAGE","bay",NW,"lab",SE],["WARD","bay",SW,"bay",NE],["NURSERY","tank",NW,"tank",SE],
		["SURGERY","lab",NW,"bay",SE],["BRIDGE","bay",NW,"tank",RIGHT],
		["SAMPLES","tank",LEFT,"lab",SE],["ICU","lab",NE,"bay",BOTTOM],["DIAGNOSTICS","lab",BOTTOM,"lab",NW],
		["SUPPLY","bay",SW,"lab",NE],["CULTURES","tank",RIGHT,"lab",SW]
	],
	Sector.COURT:[
		["VAULT","archive",TOP,"archive",SW],["REACTOR","melt",NE,"mill",SE],["SENATE","standard",NW,"standard",NE],
		["SIGNAL","relay",TOP,"relay",SW],["RECORDS","archive",NW,"archive",RIGHT],
		["CUSTOMS","standard",NE,"standard",SE],["ARCHIVE","archive",SW,"archive",NE],["ROTUNDA","standard",NW,"standard",SE],
		["RELAY","relay",NE,"archive",SW],["BRIDGE","standard",LEFT,"standard",RIGHT],
		["BUREAU","archive",LEFT,"standard",NE],["PRISON","standard",NW,"archive",BOTTOM],["UPLINK","relay",BOTTOM,"archive",NE],
		["ARMORY","archive",NW,"relay",NE],["ARRAY","relay",RIGHT,"relay",SW]
	]
}

# These bays are glazed openings *below* the flight deck. Light falls over
# the lip of each recess, while the interior travels more slowly than its rim.
static func bay_frame(c):
	# Ribbed end plates bolt each window into the surrounding sheet metal.
	var atlas = c.Textures.fetch(c.View.Deck.DECK)
	var k = atlas.get_width()/1402.0
	var ribs = Rect2(Vector2(130,60)*k,Vector2(60,183)*k)
	c.frame(CASING.grow(3),Color("484551"),Color("2e3036"))
	c.frame(CASING,Color("20212a"),Color("766a5d"))
	c.draw_rect(CASING.grow(-4),DEEP)
	for side in [-1,1]:
		c.draw_texture_rect_region(atlas,Rect2(side*176-13,-59,26,118),ribs,Color("b6a397"))

static func glass(c,ink,t):
	c.draw_rect(LAB_WINDOW,Color("07132339"))
	for side in [-1,1]:
		var y = side*48
		c.box(-171,y-2,342,4,Color("36404b"))
		c.box(-171,y-1,342,1,Color(ink,.44))
		for n in [-1,1]:
			var x = n*146
			c.box(x-17,y-2,34,4,DEEP)
			c.box(x-14,y-1,28,2,Color(ink,.7+.12*sin(t*2.7)))
		for x in [-178,178]:
			c.box(x-4,side*49-4,8,8,Color("191b22"))
			c.box(x-2,side*49-2,4,4,Color("988675"))
	for x in [-122,64]:
		c.poly([x,-44,x+26,-44,x-14,44,x-40,44],Color("b0edff10"))
	c.draw_texture_rect(c.glow,Rect2(-241,-128,482,256),false,Color(ink,.32+.055*cos(t*2.1)))

static func freight(c,t):
	# Three ore hoppers pass under the roller shutters. Clip the edge cars
	# rather than letting a sprite pop in or sweep over an adjacent lane.
	var atlas = c.Textures.fetch(c.View.ATLAS)
	var k = atlas.get_width()/1254.0
	for y in [-24,24]:
		c.box(-169,y-4,338,8,Color("27313e"))
		c.box(-169,y-2,338,2,Color("aa8763"))
	for i in 14:
		var x = i*24-166
		c.box(x,-19,6,38,Color("222633"))
		c.box(x+1,-19,2,38,Color("39404c"))
	for n in 4:
		var x = fposmod(n*124+t*32,496.0)-246
		var left = maxf(x-56,-170)
		var right = minf(x+56,170)
		if left>=right:
			continue
		var source = Rect2(Vector2(797+left-x+56,202)*k,Vector2(right-left,45)*k)
		c.draw_texture_rect_region(atlas,Rect2(left,-23,right-left,46),source,Color("e6bb91"))
	for side in [-1,1]:
		c.box(side*136-20,-44,40,88,Color("080f1e99"))
		for n in 4:
			c.box(side*136-18+n*10,-44,5,88,Color("303641"))

static func underfloor(c,key,p,t):
	var atlas = c.Textures.fetch(PITS[key])
	var drift = (p-c.CENTER)*.000074
	var size = Vector2(.71,.104)
	var center = Vector2(.50,.56)+drift
	# Under the foundry the slag flows past the same inspection window.
	if key==Sector.CINDER:
		center.y += .25*sin(t*.12)
	var sample = Rect2((center-size*.5)*atlas.get_size(),size*atlas.get_size())
	var light = Color("dcad93") if key==Sector.CINDER else Color("5ecbcc") if key==Sector.MERCY else Color("d09da7")
	c.draw_texture_rect_region(atlas,LAB_WINDOW,sample,light)

static func foundry(c,p,t):
	underfloor(c,Sector.CINDER,p,t)
	for n in 13:
		var x = 24*n-144
		c.box(x-6,-44,13,88,Color("070c14cb"))
		c.box(x-6,-44,4,88,Color("6d4336"))
	for y in [-40,40]:
		c.box(-156,y-3,312,7,Color("1b1c26"))
		c.box(-152,y-1,304,2,Color("eb722c86"))
	for n in 12:
		var k = fposmod(t*.4+n*.092,1.0)
		var x = cos(n*3.51+k*.17)*146
		c.box(x,22-k*95,2,3,Color(BRASS,.66*(1-k)))

static func turbines(c,t):
	# The intake fans counter-rotate. All blades in a fan share one mesh.
	for j in 3:
		var hub = Vector2((j-1)*104,0)
		c.draw_circle(hub,42,Color("24141b"))
		c.draw_arc(hub,40,0,TAU,36,Color("775040"),3)
		var arms = PackedVector2Array()
		for i in 9:
			var v = Vector2.from_angle(i*TAU/9+t*(.83 if j!=1 else -1.1))
			arms.append(hub+v*11)
			arms.append(hub+v*35+v.orthogonal()*12)
		c.draw_multiline(arms,Color("69514b"),11)
		c.draw_multiline(arms,Color("97765b"),2)
		c.draw_circle(hub,11,Color("a67c4c"))
		c.draw_circle(hub,8,Color("40383b"))
		c.draw_circle(hub,2,BRASS)

static func ward(c,t,slot):
	for n in 5:
		var r = Rect2(-147+n*60,-39,54,78)
		c.frame(r,Color("243849"),Color("617685"))
		c.frame(r.grow(-4),Color("081e28"),Color("184653"))
	for n in 5:
		if n!=(slot+2)%6:
			c.View.Deck.pod(c,Vector2(-120+n*60,-2),51,Color("b6e1e7"))
	var phase = .5+.5*sin(t*1.8)
	var y = -30+phase*57
	for n in 5:
		var x = n*60-120
		if n!=(slot+2)%6:
			c.box(x-20,y-3,40,6,Color(MINT,.29))
			c.box(x-20,y,40,1,Color(MINT,.85))
			c.box(x-10,31,20,2,Color(MINT,.78))
		else:
			c.box(x-10,31,20,2,Color(c.ORANGE,.74))

static func monitor(c,t):
	for i in 5:
		c.box(-149,-31+i*16,298,1,Color("213d44"))
	for i in 19:
		c.box(-144+i*16,-32,1,65,Color("213d44"))
	var path = PackedVector2Array()
	for x in [-110,-36,38,112]:
		path.append_array(PackedVector2Array([Vector2(x-37,4),Vector2(x-24,4),Vector2(x-19,-3),Vector2(x-13,4),Vector2(x-6,4),
			Vector2(x-3,12),Vector2(x+1,-23),Vector2(x+4,18),Vector2(x+10,4),Vector2(x+37,4)]))
	c.draw_polyline(path,Color(MINT,.13),5)
	c.draw_polyline(path,Color(MINT,.78),1.9)
	var x = fposmod(t*76,285)-142
	c.box(x-4,-32,9,65,Color(MINT,.14))
	c.box(x,-32,1,65,Color(MINT,.62))

static func quarantine(c,p,t):
	underfloor(c,Sector.MERCY,p,t)
	for i in 12:
		var phase = fposmod(i*.087+t*.22,1.0)
		var pos = Vector2(144*cos(i*51.6+phase*.14),38-phase*77)
		c.draw_circle(pos,1+i%3,Color(MINT,.24))
	for x in [-84,0,84]:
		c.box(x-5,-44,10,88,Color("082234"))
		c.box(x-4,-44,3,88,Color("6e8795"))
		c.box(x-3,-32,1,64,Color(MINT,.75))

static func archive(c,p,t):
	underfloor(c,Sector.COURT,p,t)
	for n in 8:
		var x = n*38-149
		c.frame(Rect2(x,-37,31,74),Color("171725ba"),Color("524252"))
		c.box(x+2,-34,2,68,Color("705450"))
		for i in 6:
			var y = i*11-29
			var on = fposmod(i*.116+n*.3+t*.86,1.0)<.52
			c.box(x+7,y,19,3,Color(BRASS,.57 if on else .11))

static func relay(c,p,t):
	underfloor(c,Sector.COURT,p,t)
	var atlas = c.Textures.fetch(c.STRUCTURES)
	for x in [-107,0,107]:
		c.draw_texture_rect_region(atlas,Rect2(x-34,-39,68,77),c.PADS[2][0],Color("b29c92"))
	for x in [-107,0,107]:
		var point = Vector2(x,-2)
		var axis = Vector2.from_angle(t*1.3+x)
		c.draw_line(point,point+axis*27,Color("ffdaa1d5"),2.4)
		c.draw_arc(point,32,t*1.3+x-.63,t*1.3+x,10,Color(BRASS,.5),3)

static func insignia(c,color):
	c.poly([-15,-18,0,-25,16,-18,9,4,0,31,-10,4],color)
	for side in [-1,1]:
		for n in 3:
			var y = n*13-16
			var span = side*(95-18*n)
			var inner = side*(20-2*n)
			c.poly([inner,y,span,y-21,span-11*side,y-8,inner,y+9],color)

static func standard(c,p,scale_factor):
	# Woven pennant hanging over a machinery shaft in the High Court.
	c.draw_set_transform(p,0,Vector2.ONE*scale_factor)
	var fallen = c.run.record.taken.has(c.run.map.boss())
	if fallen:
		c.poly([-58,-173,58,-173,58,116,23,145,18,103,9,136,-7,62,-15,151,-36,81,-39,130,-58,116],Color("31202a"))
	else:
		c.poly([-58,-173,58,-173,58,116,0,164,-58,116],Color("5c1829"))
	for side in [-1,1]:
		c.box(side*48-2,-171,4,282,Color("ae744a"))
		c.box(side*43,-171,1,283,Color("ddac71"))
		if not fallen:
			c.draw_line(Vector2(side*48,109),Vector2(0,147),Color("ae744a"),4)
		c.box(side*32-9,-171,18,278,Color("2e101e42"))
	c.box(-72,-180,144,15,Color("29212b"))
	c.box(-68,-177,136,6,Color("bc865a"))
	c.draw_set_transform(p,0,Vector2.ONE*.44*scale_factor)
	insignia(c,Color("756059") if fallen else Color("e2b572"))

static func station(c,id,slot,kind,mount,pos,t):
	var p = pos+Vector2(mount.x,mount.y)
	if not VISIBLE.grow(213*mount.w).has_point(p):
		return
	if kind=="standard":
		standard(c,p,mount.w*.89)
	else:
		var light = BRASS
		c.draw_set_transform(p,mount.z,Vector2.ONE*mount.w)
		bay_frame(c)
		match kind:
			"freight": freight(c,t)
			"mill": turbines(c,t)
			"melt":
				light = c.ORANGE
				foundry(c,p,t)
			"bay":
				light = c.AQUA
				ward(c,t,slot+id)
			"lab":
				light = MINT
				monitor(c,t)
			"tank":
				light = MINT
				quarantine(c,p,t)
			"archive": archive(c,p,t)
			"relay": relay(c,p,t)
		glass(c,light,t)
	c.draw_set_transform(Vector2.ZERO)

static func furnish(c,pos,id,area,t):
	var detail = ROOMS[area][id]
	station(c,id,0,detail[1],detail[2],pos,t+id*1.03)
	station(c,id,1,detail[3],detail[4],pos,t+id*1.03+7.2)
	# A recessed pair frames the hatch onto each freighter's bridge.
	if id==9 and area!=Sector.COURT:
		station(c,id,2,detail[1],SW,pos,t+id)
