extends RefCounted

# Draw directly from the in-flight textures. This view never spawns targets,
# rolls loot or changes the active sortie.
const NAMES = ["Linked formation","Supply convoy","Armed freighter"]
const CAPTION = ["PILOT AND ABOVE   /   OVERRUN","FOUR SHIPMENTS PER SECTOR","APPROACH AT 01:02"]
const TACTICS = [
	[
		"Follow the gold links to the leader.",
		"Line up your main gun or spend a",
		"charged shot before the ring closes.",
		"",
		"The escorts explode with their leader.",
		"Earn 1,500 points and recharge",
		"one cell.",
		"",
		"Red sights mark the firing lines.",
		"Move sideways to dodge the volley."
	],
	[
		"Shoot the two red escorts first.",
		"Wait for the cargo marker to turn",
		"green before firing at the cargo.",
		"",
		"Each intact shipment earns a spore.",
		"Recover all four to earn a living",
		"part for your ship.",
		"",
		"Need to clear a path instead?",
		"Blast the cargo to hit nearby enemies."
	],
	[
		"Line up under a bay.",
		"Shoot when the arrow appears.",
		"",
		"Purple gives a chip.",
		"Break the reactor for a socketed epic.",
		"",
		"Green gives a spore.",
		"Hit both guns, then the core for a graft.",
		"",
		"Priority mount sets the part type."
	]
]
const ACCENTS = [[0,4,8],[0,4,8],[0,3,6,9]]

static func ship(c,p,kind,width):
	var sheet = c.pilot.FIGHTERS[kind][0]
	var size = sheet.size*(width/sheet.size.x)
	c.draw_texture_rect_region(c.Textures.fetch(c.pilot.FLEET),Rect2(p-size*.5,size),sheet)

static func formation(c,p,phase):
	var lead = p-Vector2(0,8)
	for sign_x in [-1,1]:
		for i in 2:
			var escort = lead+Vector2((95+56*i)*sign_x,37+i*40)
			c.draw_dashed_line(lead,escort,c.ORANGE,2,8)
		for i in 2:
			ship(c,lead+Vector2((95+56*i)*sign_x,37+i*40),"weaver",67)
		c.chevron(lead+Vector2(74*sign_x,0),c.ORANGE,1.1,-sign_x)
	ship(c,lead,"heavy",108)
	c.ring(lead.x,lead.y,63,c.STEEL,4)
	c.draw_arc(lead,63,-PI/2,TAU*(1-phase)-PI/2,48,c.ORANGE if phase<.6 else c.RED,5,true)

static func traffic(c,p,phase):
	var fleet = c.pilot.field.convoy
	for i in 3:
		var cargo = i==1
		var center = p+Vector2((i-1)*119,(1-i)*35+14*(phase-.5))
		var sprite = fleet.SPRITES[1 if cargo else 4]
		var size = sprite.size*((136 if cargo else 82)/sprite.size.y)
		c.draw_texture_rect_region(c.Textures.fetch(fleet.ART),Rect2(center-size*.5,size),sprite)
		var color = fleet.CARGO if cargo else fleet.GUARD
		for a in [-1,1]:
			for b in [-1,1]:
				var corner = center+(size*.5+Vector2(7,8))*Vector2(a,b)
				c.draw_polyline(PackedVector2Array([corner-Vector2(a*14,0),corner,corner-Vector2(0,b*14)]),color,3)
		c.middle(center.x,center.y+size.y*.5+28,"3" if cargo else str(1+i/2),16,color,true)

static func bays(c,p):
	var d = c.pilot.field.dread
	var gear = c.pilot.gear
	var slot = maxi(0,gear.priority_slot)
	c.draw_texture_rect_region(c.Textures.fetch(d.ART),Rect2(p-Vector2(184,105),Vector2(368,210)),Rect2(78,640,868,496),Color("abc3dd"))
	c.draw_circle(p-Vector2(0,46),25,c.INK)
	c.ring(p.x,p.y-46,24,d.AMBER,3)
	c.draw_circle(p-Vector2(0,46),10,d.AMBER)
	for i in 2:
		var center = p+Vector2(-77+i*154,49)
		var hue = d.PURPLE if i==0 else d.LIME
		c.frame(Rect2(center-Vector2(44,42),Vector2(88,84)),c.INK,hue)
		var item = {"slot":slot,"model":0 if i==0 else gear.Bio.MODELS[slot],"living":i==1}
		c.icon(item,center,72)

static func manual(c):
	var phase = .43 if c.pilot.options.values.reduced_motion else fposmod(c.time/3,1)
	for i in 3:
		var x = 74+i*438
		var center = Vector2(x+208,369)
		var tint = [c.ORANGE,c.GREEN,c.AQUA][i]
		c.frame(Rect2(x,168,416,569),c.PANEL,c.STEEL)
		c.caption(x+24,202,CAPTION[i],18,tint)
		c.label(x+23,237,NAMES[i],25,c.ICE,true)
		c.box(x+24,264,368,210,c.INK)
		match i:
			0: formation(c,center,phase)
			1: traffic(c,center,phase)
			2: bays(c,center)
		for n in TACTICS[i].size():
			var important = n in ACCENTS[i]
			c.label(x+24,506+22*n,TACTICS[i][n],17,tint if important else c.ICE,important)
