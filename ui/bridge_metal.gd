extends RefCounted

# Repeated bevels and inlays are static geometry. Compile them once, then
# pose the whole mechanism with one draw call at either chart or flight size.
const INK = Color("080c19")
const BRASS = Color("ffc36a")
static var jaw: ArrayMesh
static var crown: ArrayMesh
var vertices = PackedVector2Array()
var colors = PackedColorArray()

func triangle(a,b,c,tint,x=tint,y=tint):
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	colors.append(tint)
	colors.append(x)
	colors.append(y)

func band(center,r,a,b,steps,tint,width):
	var axis = Vector2.from_angle(a)
	var inner = maxf(0,r-width*.5)
	var outer = r+width*.5
	for i in steps:
		var next = Vector2.from_angle(lerpf(a,b,(i+1.0)/steps))
		triangle(center+axis*inner,center+axis*outer,center+next*outer,tint)
		if inner>0:
			triangle(center+next*outer,center+next*inner,center+axis*inner,tint)
		axis = next

func panel(angle,r):
	var p = Vector2.ZERO
	band(p,r,angle+.003,angle+.623,12,INK,17)
	band(p,r,angle+.019,angle+.603,12,Color("923221"),13)
	band(p,r+2,angle+.021,angle+.601,12,Color("da622e"),7)
	band(p,r+4,angle+.024,angle+.598,12,BRASS,3)
	band(p,r+6,angle+.038,angle+.56,12,Color("ffefca"),1)
	band(p,r-3,angle+.036,angle+.588,12,Color("341f2a"),3)
	for a in [.085,.537]:
		var bolt = Vector2.from_angle(angle+a)*(r-2)
		band(bolt,1.35,0,TAU,9,INK,2.7)
		band(bolt-Vector2(.4,.7),.8,0,TAU,8,Color("e3b49b"),1.6)
	for i in 3:
		var axis = Vector2.from_angle(angle+.197+.09*i)
		var side = axis.orthogonal()
		var a = axis*(r+4)
		var b = axis*(r-2)+side*3
		triangle(a-side,a+side,b+side,INK)
		triangle(b+side,b-side,a-side,INK)

func spike(axis,length):
	var mid = axis*53
	var normal = axis.orthogonal()
	var tip = axis*length
	var base = axis*32
	for side in [-1,1]:
		triangle(base,mid+normal*side*9,tip,INK)
	tip -= axis*4
	triangle(base,mid-normal*6,tip,Color("774026"),BRASS,Color("fff6e5"))
	triangle(base,mid+normal*6,tip,Color("301c25"),Color("864029"),BRASS)
	triangle(mid+axis*7-normal,mid+axis*7+normal,mid+axis*16,Color("ffd7ff"))

func jewel(a):
	var p = Vector2.ZERO
	band(p,56,a+.01,a+.38,9,INK,9)
	band(p,56,a+.021,a+.37,9,Color("99512d"),6)
	band(p,57,a+.021,a+.37,9,BRASS,2)
	band(p,54,a+.029,a+.186,9,Color("fff6db"),1.3)
	var facet = Vector2.from_angle(a+.194)*56
	band(facet,1.7,0,TAU,9,INK,3.4)
	band(facet,1,0,TAU,8,Color("dc8aff"),2)

func mesh():
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var built = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return built

static func press():
	if not jaw:
		var metal = new()
		for i in 5:
			metal.panel(i*PI*.2,65.0+3*sin(i*.5*PI))
		jaw = metal.mesh()
	return jaw

static func diadem():
	if not crown:
		var metal = new()
		for side in [-1,1]:
			for i in 3:
				metal.spike(Vector2.UP.rotated((-1.24+.49*i)*side),87 if i==0 else 79)
		for i in 8:
			metal.jewel(PI+i*PI*.125)
		crown = metal.mesh()
	return crown
