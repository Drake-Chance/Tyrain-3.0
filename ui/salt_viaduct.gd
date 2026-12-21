extends RefCounted

# Bake the civil engineering into one mesh per line. Repainting every
# trestle and safety rail each frame is expensive, even on a short crossing.
const Coast = preload("res://ui/salt_coast.gd")
const Fight = preload("res://world/tide_fight.gd")
const Tide = Fight.Tide
const INK = Color("0a151d")
const BASE = Color("242b34")
const STEEL = Color("4c5157")
const COPPER = Color("bd7841")
const LAMP = Color("fed890")
const SHADE = Color("0614209e")
const DROP = Vector2(12,22)
var points = PackedVector2Array()
var pigment = PackedColorArray()

func triangle(a,b,c,t,u,v):
	points.append(a)
	points.append(b)
	points.append(c)
	pigment.append(t)
	pigment.append(u)
	pigment.append(v)

func strip(a,b,w,upper,lower=upper):
	var side = a.direction_to(b).orthogonal()*(w*.5)
	triangle(a+side,a-side,b-side,upper,lower,lower)
	triangle(a+side,b-side,b+side,upper,lower,upper)

func drum(p,r,n,tint):
	var last = Vector2(r,0)
	for i in n:
		var v = Vector2.from_angle(TAU*(i+1)/n)*r
		triangle(p,p+last,p+v,tint,tint,tint)
		last = v

func pontoon(p,axis,span):
	var y = axis.orthogonal()
	var foot = p+y*span
	var toe = p-y*span
	strip(toe+DROP,foot+DROP,34,SHADE)
	strip(toe,foot,32,INK)
	strip(toe,foot,27,STEEL,BASE)
	for sign_y in [-1,1]:
		var anchor = p+y*span*sign_y
		drum(anchor+DROP*.33,17,8,SHADE)
		drum(anchor,16,8,INK)
		drum(anchor,13,8,STEEL)
		drum(anchor+Vector2(-1,-2),10,8,BASE)
		strip(anchor-axis*4,anchor+axis*4,12,COPPER,INK)
		strip(anchor-axis*4,anchor+axis*4,3,LAMP)

func viaduct(a,b,artery):
	var axis = a.direction_to(b)
	var norm = axis.orthogonal()
	var width = 31 if artery else 25
	var length = a.distance_to(b)
	var anchors = maxi(1,roundi(length/163))
	var ties = maxi(1,roundi(length/35))
	for n in anchors:
		var foot = a.lerp(b,(n+.5)/anchors)
		if not Coast.land(foot):
			pontoon(foot,axis,width+6)
	strip(a,b,width*2,INK)
	strip(a,b,width*2-5,Color("695647"),BASE)
	strip(a,b,width*2-13,INK)
	strip(a,b,width*2-20,Color("34353b"),Color("1d2632"))
	for n in ties:
		var mid = a.lerp(b,(n+.5)/ties)
		strip(mid-axis*8,mid+axis*8,2,Color("b19875"))
		if not n%2:
			strip(mid+norm*width,mid-norm*width,1.8,Color("05142684"))
	for side in [-1,1]:
		var dir = side*norm
		var pipe = dir*(width-6)
		strip(a+pipe,b+pipe,7,INK)
		strip(a+pipe,b+pipe,5,Color("ad7945"),Color("523229"))
		var margin = dir*(width-14)
		strip(a+margin,b+margin,1.7,Color("89775e"))
		for n in ties:
			var middle = a.lerp(b,(n+.24)/ties)+pipe
			strip(middle-dir*4,middle+dir*4,6,INK)
			strip(middle-dir*3,middle+dir*3,3,STEEL)
			if not n%4:
				var lamp = middle+dir*6
				strip(lamp-axis*8,lamp+axis*8,5,BASE)
				strip(lamp-axis*5,lamp+axis*5,2.6,LAMP)

func junction(p):
	drum(p+DROP,39,12,SHADE)
	drum(p,39,12,INK)
	drum(p,36,12,Color("6a6155"))
	drum(p,32,12,BASE)
	drum(p,20,12,Color("373c45"))
	for i in 8:
		var arm = Vector2.from_angle((i+.5)*PI*.25)
		strip(p+arm*26,p+arm*32,8,COPPER)

func hose(a,b):
	# Delivery pipes connect the two defensive batteries to their rig.
	var dir = a.direction_to(b).orthogonal()
	strip(a+DROP*.39,b+DROP*.39,23,SHADE)
	strip(a,b,23,INK)
	for side in [-1,1]:
		var lane = dir*6*side
		strip(a+lane,b+lane,9,Color("916749"),Color("3a322f"))
		strip(a+lane,b+lane,3,Color("c99963"))
	for n in 5:
		var p = a.lerp(b,.46+n*.063)
		strip(p-dir*13,p+dir*13,7,INK)
		strip(p-dir*13,p+dir*13,4,Color("63626c"),Color("2d323f"))

func finish(uv=null):
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = pigment
	if uv!=null:
		arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

# Resolve bends and turnouts above all connecting track, so a branch can
# meet the main line at any angle without a guardrail across its entrance.
static func crossing():
	var build = new()
	build.junction(Vector2.ZERO)
	return build.finish()

static func line(path,artery):
	var build = new()
	var inlay = new()
	var uv = PackedVector2Array()
	var curve = Curve2D.new()
	var region = Rect2(path[0],Vector2.ZERO)
	for p in path:
		curve.add_point(p)
		region = region.expand(p)
	for j in range(1,path.size()):
		build.strip(path[j-1]+DROP,path[j]+DROP,66 if artery else 54,SHADE)
	for j in range(1,path.size()):
		build.viaduct(path[j-1],path[j],artery)
		var a = path[j-1]
		var b = path[j]
		var count = maxi(1,roundi(a.distance_to(b)/200))
		for k in count:
			var lo = a.lerp(b,k/float(count))
			var hi = a.lerp(b,(k+1.0)/count)
			inlay.strip(lo,hi,53 if artery else 42,Color("d0abbca8"))
			uv.append_array([Vector2(.065,.038),Vector2(.065,.212),Vector2(.908,.212),
					Vector2(.065,.038),Vector2(.908,.212),Vector2(.908,.038)])
	var length = curve.get_baked_length()
	return {"mesh":build.finish(),"panels":inlay.finish(uv),"curve":curve,"length":length,
		"region":region.grow(83)}

static func paving():
	var build = new()
	var uv = PackedVector2Array()
	build.drum(Vector2.ZERO,109,16,Color.WHITE)
	for p in build.points:
		uv.append(Vector2(.5,.5)+p*Vector2(.0041,.00456))
	return build.finish(uv)

static func platform():
	# Standardized in metres, then scaled to fit the installation.
	var build = new()
	var p = Vector2.ZERO
	build.drum(DROP,129,16,SHADE)
	for tier in [[132,INK],[129,STEEL],[124,BASE],[117,INK],[111,STEEL],[108,BASE]]:
		build.drum(p,tier[0],16,tier[1])
	for i in 16:
		var v = Vector2.from_angle((i+.5)*TAU/16)
		var along = v.orthogonal()
		var anchor = v*120
		if i%2:
			build.strip(anchor-along*16,anchor+along*16,5,Color("766351"))
			for n in range(-2,3):
				var seam = anchor+along*n*6
				build.strip(seam-v*4,seam+v*4,3,INK)
		else:
			build.strip(anchor-v*21,anchor+v*13,33,INK)
			build.strip(anchor-v*19,anchor+v*9,26,Color("64645e"),BASE)
			build.strip(anchor-v*9,anchor+v*8,17,Color("844723"),COPPER)
			build.strip(anchor-along*8,anchor+along*8,3,LAMP)
	return build.finish()

static func pipes(index):
	var build = new()
	for j in 2:
		build.hose(Tide.SITES[index],Fight.battery_pos(index,j))
	return build.finish()
