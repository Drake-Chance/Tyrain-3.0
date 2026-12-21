extends RefCounted

# Regions are shared by the chart, deployed mechanisms and wreckage.
# Coordinates on these models are in world units at the 78 px hit radius.
const Metal = preload("res://ui/bridge_metal.gd")
const Sector = preload("res://world/rogue_map.gd")
const Textures = preload("res://world/textures.gd")
const SHEETS = ["res://assets/officers.png","res://assets/strike.png",
	"res://assets/engines.png","res://assets/rare.png"]
const GRID = [Vector2(3,2),Vector2(3,2),Vector2(4,3),Vector2(2,2)]
const INK = Color("080c19")
const BRASS = Color("ffc36a")
const MINT = Color("6effcf")
const GLOW = {Sector.CINDER:Color("ffab54"),Sector.MERCY:Color("6ad8ff"),Sector.COURT:Color("dc8aff")}
const FRAME = {Sector.CINDER:1,Sector.MERCY:0,Sector.COURT:2}
const PART = {Sector.CINDER:Vector2i(1,1),Sector.MERCY:Vector2i(2,4),Sector.COURT:Vector2i(1,2)}
const MODULE_SIZE = {Sector.CINDER:Vector2(50,88),Sector.MERCY:Vector2(50,70),Sector.COURT:Vector2(47,76)}
const CORE = {Sector.CINDER:Vector2i(3,2),Sector.MERCY:Vector2i(0,3),Sector.COURT:Vector2i(0,5)}

static func paths(area):
	return [SHEETS[0],SHEETS[PART[area].x],SHEETS[CORE[area].x]]

static func source(id,extent):
	var cells = GRID[id.x]
	var cell = extent/cells
	var pos = Vector2(fmod(id.y,cells.x),floori(id.y/cells.x))*cell
	return Rect2(pos,cell).grow(-2)

static func part(c,basis,id,size,tint):
	var sheet = Textures.fetch(SHEETS[id.x])
	c.draw_set_transform_matrix(basis)
	c.draw_texture_rect_region(sheet,Rect2(-size*.5,size),source(id,sheet.get_size()),tint)

static func frame(c,basis,area,tint):
	part(c,basis,Vector2i(0,FRAME[area]),Vector2(163,165),tint)

static func piston(c,p,q,width,accent):
	var normal = p.direction_to(q).orthogonal()
	c.draw_line(p,q,INK,width+5,true)
	c.draw_line(p,q,Color("574a56"),width,true)
	c.draw_line(p-normal*width*.31,q-normal*width*.31,accent,width*.16,true)
	c.draw_line(p+normal*width*.33,q+normal*width*.33,Color("262237"),width*.27,true)
	for i in 3:
		var center = p.lerp(q,.33+.17*i)
		c.draw_line(center-normal*width*.42,center+normal*width*.42,INK,2,true)

static func press(c,basis,stage,k,t,tint):
	# Krail's press pistons retract before a stamp, opening a gap around
	# the furnace. The housing leaves only the rear heat vent unshielded.
	var area = Sector.CINDER
	var stroke = k*k*14
	var spread = 54 if stage==1 else 61
	for side in [-1,1]:
		c.draw_set_transform_matrix(basis)
		var p = Vector2(side*spread,7-stroke)
		piston(c,p-Vector2(0,44),p+Vector2(0,33),23,BRASS)
		piston(c,p-Vector2(side*33,-24),p+Vector2(0,19),16,BRASS)
		part(c,basis.translated_local(p),PART[area],MODULE_SIZE[area],tint)
	var fire = basis.translated_local(Vector2(0,-44)).rotated_local(t*.45)
	part(c,fire,CORE[area],Vector2(72,72),tint)
	c.draw_set_transform_matrix(basis.scaled_local(Vector2.ONE*(1-.089*k)))
	c.draw_mesh(Metal.press(),null)

static func surgeon(c,basis,stage,k,t,tint):
	# The four vanes articulate in pairs. Stage two brings the lower
	# blades forward and exposes the six-point crest on the drone.
	var area = Sector.MERCY
	var spread = .37 if stage==1 else .68
	for side in [-1,1]:
		for sign_y in [-1,1]:
			var elbow = Vector2(side*(50+5*k),sign_y*(31+6*k))
			var wrist = elbow*.86
			c.draw_set_transform_matrix(basis)
			piston(c,elbow*.53,wrist,14,GLOW[area])
			var cant = PI*.5-spread+.06*sin(t*3)+.52*k
			var angle = PI*.5*(1-sign_y)-cant*side*sign_y
			var mount = basis.translated_local(elbow).rotated_local(angle)
			part(c,mount,PART[area],MODULE_SIZE[area],tint)
			for x in [-13,13]:
				c.draw_line(Vector2(x,11),Vector2(x*.71,27),GLOW[area],2,true)
	var hub = basis.rotated_local(.55*t)
	part(c,hub,CORE[area],Vector2(85,85),tint)
	for i in 6:
		var p = Vector2.from_angle(i*PI/3-PI*.5)
		c.draw_line(p*31,p*35,Color.WHITE,2.5,true)

static func diadem(c,basis,stage,k,t,tint):
	# The chancellor carries a Ministry crown. Gold spars radiate from
	# the lens and separate when the second phase unfolds.
	var area = Sector.COURT
	var lift = .085 if stage==2 else 0.0
	c.draw_set_transform_matrix(basis.scaled_local(Vector2.ONE*(1+lift+.041*k)))
	c.draw_mesh(Metal.diadem(),null)
	for side in [-1,1]:
		var p = Vector2(side*(53+8*k),16)
		var mount = basis.translated_local(p).rotated_local(side*(.25 if stage==1 else .66))
		part(c,mount,PART[area],MODULE_SIZE[area],tint)
	part(c,basis.rotated_local(-t*.35),CORE[area],Vector2(91,91),tint)
	for i in 4:
		var axis = Vector2.from_angle(i*PI*.5)
		c.draw_line(axis*24,axis*41,BRASS,3,true)

static func body(c,basis,area,stage,k,t,tint):
	frame(c,basis,area,tint)
	match area:
		Sector.CINDER: press(c,basis,stage,k,t,tint)
		Sector.MERCY: surgeon(c,basis,stage,k,t,tint)
		Sector.COURT: diadem(c,basis,stage,k,t,tint)
	c.draw_set_transform_matrix(basis)

static func model(c,p,r,area,angle=0.0,stage=1):
	if not FRAME.has(area):
		return
	var basis = Transform2D(angle+PI,p).scaled_local(Vector2.ONE*r/78.0)
	body(c,basis,area,stage,0,0,Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
