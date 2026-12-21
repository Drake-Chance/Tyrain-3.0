extends RefCounted

const Viaduct = preload("res://ui/salt_viaduct.gd")
const Coast = Viaduct.Coast
const Fight = Viaduct.Fight
const Tide = Viaduct.Tide
const Traffic = preload("res://world/convoy.gd")
const Yards = preload("res://ui/salt_yards.gd")
const SCREEN = Rect2(0,49,1440,800)
const DECK = Yards.DECK
const ART = [Traffic.ART,DECK]
var lines = []
var pipes = []
var apron:ArrayMesh
var paving:ArrayMesh
var turns:ArrayMesh
var joints = PackedVector2Array()

func prepare():
	if apron:
		return
	var paths = Coast.roads()
	for i in paths.size():
		lines.append(Viaduct.line(paths[i],i<4))
		for j in range(1,paths[i].size()-1):
			joints.append(paths[i][j])
	for i in 3:
		pipes.append(Viaduct.pipes(i))
	apron = Viaduct.platform()
	paving = Viaduct.paving()
	turns = Viaduct.crossing()

static func rolling_stock(c,d,line,t,index):
	var path = line.curve
	var atlas = c.Textures.fetch(Traffic.ART)
	var truck = index%3==0
	var crop = Traffic.SPRITES[1 if truck else 2]
	var size = Vector2(16,32) if truck else Vector2(14,38)
	var dest = Rect2(-size*.5,size)
	var cadence = 28.0 if truck else 70.0
	var gap = 42 if truck else 37
	var run = line.length+gap*4
	for direction in [1,-1]:
		var k = fposmod(t*cadence+281*index+(456 if direction>0 else 0),run)
		for i in (2 if truck else 3):
			var distance = k-i*gap
			if direction<0:
				distance = line.length-distance
			if distance<0 or distance>line.length:
				continue
			var p = d+path.sample_baked(distance)
			if not SCREEN.grow(40).has_point(p):
				continue
			var start = path.sample_baked(distance-16)
			var end = path.sample_baked(distance+16)
			var axis = start.direction_to(end)*direction
			p += axis.orthogonal()*(11 if index<4 else 8)
			c.draw_set_transform(p,Vector2.UP.angle_to(axis))
			c.draw_texture_rect_region(atlas,Rect2(dest.position+Vector2(1,3),size),crop,Color("020c1bb0"))
			c.draw_texture_rect_region(atlas,dest,crop,Color("cbb791") if truck else Color("9fcac7"))
			if not i:
				c.halo(Vector2(0,-18),15,Color("c4fff596"))
				c.draw_line(Vector2(-4,-17),Vector2(4,-17),Color("fff0c8"),2,true)
			c.draw_set_transform(Vector2.ZERO)

func pad(c,p,r,active):
	if not SCREEN.grow(156).has_point(p):
		return
	var pose = Transform2D(0,p).scaled_local(Vector2.ONE*r/132.0)
	c.draw_mesh(apron,null,pose,Color.WHITE if active else Color("6c757d"))
	c.draw_mesh(paving,c.Textures.fetch(DECK),pose,Color("c4b489") if active else Color("645646"))
	if active and r>100:
		for i in 4:
			var v = Vector2.from_angle((i+.25)*PI*.5)
			c.halo(p+v*r*.91,21,Color("ffb46475"))

func paint(c,d,t):
	Yards.paint(c,d,t)
	var world = Rect2(SCREEN.position-d,SCREEN.size)
	var shift = Transform2D(0,d)
	for i in lines.size():
		var line = lines[i]
		if not line.region.intersects(world):
			continue
		c.draw_mesh(line.mesh,null,shift)
		c.draw_mesh(line.panels,c.Textures.fetch(DECK),shift)
	for p in joints:
		if SCREEN.grow(62).has_point(p+d):
			var joint = Transform2D(0,p+d)
			c.draw_mesh(turns,null,joint)
			c.draw_mesh(paving,c.Textures.fetch(DECK),joint.scaled_local(Vector2(.22,.22)),Color("ded0b9"))
	for i in lines.size():
		if lines[i].region.intersects(world):
			rolling_stock(c,d,lines[i],t,i)
	Yards.gantry(c,d,t)
	for i in Tide.SITES.size():
		var p = Tide.SITES[i]+d
		if not SCREEN.grow(438).has_point(p):
			continue
		var live = not c.run.record.taken.has(Tide.id(i))
		c.draw_mesh(pipes[i],null,shift,Color.WHITE if live else Color("889499"))
		pad(c,p,134,live)
		for j in 2:
			pad(c,Fight.battery_pos(i,j)+d,57,not c.run.record.taken.has(Fight.battery_id(i,j)))
	for p in Tide.CACHES:
		pad(c,p+d,65,true)
	pad(c,Tide.EXIT+d,121,true)
	pad(c,Vector2(-334,-66)+d,79,true)
