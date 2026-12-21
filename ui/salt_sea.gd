extends RefCounted

const Coast = preload("res://ui/salt_coast.gd")
const Tide = preload("res://world/tide.gd")
const Descent = preload("res://ui/salt_descent.gd")
const WATER = preload("res://ui/salt_sea.gdshader")
const ROCK = "res://assets/plant.png"
const GREEN = "res://assets/delta.png"
const GRID = Vector2i(448,216)
var bed:ImageTexture
var grain:ImageTexture
var pressure = Vector3.ZERO
var last_time = -1.0

# Build an 8-bit depth chart once on first descent. Each texel spans 16 m.
# Scan-convert the same survey polygons used by navigation and the soundscape.
static func survey():
	var image := Image.create_empty(GRID.x,GRID.y,false,Image.FORMAT_R8)
	var scale_factor := Vector2(GRID)/Tide.BOUNDS.size
	for bank:PackedVector2Array in Coast.shores():
		var ring := PackedVector2Array()
		for p:Vector2 in bank:
			ring.append((p-Tide.BOUNDS.position)*scale_factor)
		for y in GRID.y:
			var pos:float = y+.5
			var xs := PackedFloat32Array()
			var start := ring[-1]
			for end:Vector2 in ring:
				if (start.y>pos)!=(end.y>pos):
					xs.append(lerpf(start.x,end.x,(pos-start.y)/(end.y-start.y)))
				start = end
			xs.sort()
			for j in range(0,xs.size(),2):
				var x := roundi(xs[j])
				var width := roundi(xs[j+1])-x
				if width>0:
					image.fill_rect(Rect2i(x,y,width,1),Color.WHITE)
	return image.get_data()

# Two chamfer sweeps estimate the distance to breaking water. Horizontal and
# diagonal costs are 16 and 23, with half a cell at the land/water interface.
static func depth():
	var src:PackedByteArray = survey()
	var d := PackedByteArray()
	d.resize(src.size())
	d.fill(250)
	for y in GRID.y:
		var start:int = y*GRID.x
		for x in GRID.x:
			var j:int = start+x
			if x and src[j]!=src[j-1]:
				d[j] = 8
				d[j-1] = 8
			if y and src[j]!=src[j-GRID.x]:
				d[j] = 8
				d[j-GRID.x] = 8
	for y in range(1,GRID.y):
		var start:int = y*GRID.x
		for j in range(start+1,start+GRID.x-1):
			var col:int = j-GRID.x
			d[j] = mini(d[j],mini(mini(d[j-1],d[col])+16,mini(d[col+1],d[col-1])+23))
	for y in range(GRID.y-2,-1,-1):
		var start:int = y*GRID.x
		for j in range(start+GRID.x-2,start,-1):
			var col:int = j+GRID.x
			d[j] = mini(d[j],mini(mini(d[j+1],d[col])+16,mini(d[col+1],d[col-1])+23))
	for y in GRID.y:
		var start:int = y*GRID.x
		d[start] = d[start+1]
		d[start+GRID.x-1] = d[start+GRID.x-2]
	for j in src.size():
		src[j] = 128+((1 if src[j] else -1)*(d[j]>>1))
	return Image.create_from_data(GRID.x,GRID.y,false,Image.FORMAT_R8,src)

func prepare(layer,c):
	last_time = -1.
	if not bed:
		bed = ImageTexture.create_from_image(depth())
		var source = FastNoiseLite.new()
		source.seed = 681
		source.frequency = .028
		source.fractal_octaves = 4
		grain = ImageTexture.create_from_image(source.get_seamless_image(256,256))
	layer.texture = bed
	layer.scale = Vector2(1440,900)/Vector2(GRID)
	var mat = layer.material
	mat.set_shader_parameter("chart_scale",Vector2.ONE/Tide.BOUNDS.size)
	mat.set_shader_parameter("dredge",Tide.DREDGE)
	mat.set_shader_parameter("intake",Tide.SITES[0])
	mat.set_shader_parameter("north",Tide.SITES[1])
	mat.set_shader_parameter("south",Tide.SITES[2])
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("reefs",c.Textures.fetch(Descent.REEF))
	mat.set_shader_parameter("shelf",c.Textures.fetch(ROCK))
	mat.set_shader_parameter("canopy",c.Textures.fetch(GREEN))
	mat.set_shader_parameter("undersea",c.Textures.fetch(c.View.ATLAS))

func update(layer,c,t,d):
	var pumps = Vector3.ZERO
	for i in 3:
		pumps[i] = 0.0 if c.run.record.taken.has(Tide.id(i)) else 1.0
	var mat = layer.material
	var still = c.options.values.reduced_motion
	var velocity = c.run.speed if not still else Vector2.ZERO
	var dir = velocity.normalized()
	var lift = smoothstep(55.0,345.0,velocity.length())
	# Let the slick dissipate as a pump fails. The initial state, including
	# loading a return visit, always comes from the pilot's actual record.
	pressure = pumps if still or last_time<0.0 else pressure.move_toward(pumps,maxf(0.0,t-last_time)*.61)
	last_time = t
	mat.set_shader_parameter("phase",t)
	mat.set_shader_parameter("camera",-d)
	mat.set_shader_parameter("pilot",c.run.pos)
	mat.set_shader_parameter("slipstream",Vector3(dir.x,dir.y,lift))
	mat.set_shader_parameter("pumping",pressure)
	mat.set_shader_parameter("calm",c.options.values.low_flash)
	mat.set_shader_parameter("parallax",Vector2.ZERO if still else (c.CENTER-d-Tide.DREDGE)*.13)
