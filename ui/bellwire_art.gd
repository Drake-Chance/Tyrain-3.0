extends RefCounted

const Loot = preload("res://world/foundry_loot.gd")
const LIFE = .37
const INK = Color("06111d")
const CORE = Color("fff9d2")

# Reuse three separate components of the engine atlas. The gold jaws
# face the bow and leave space between them for the live conductor.
const VANES = Rect2(728,728,354,354)
const DRIVE = Rect2(367,6,350,350)
const YOKE = Rect2(400,367,286,346)

static func model(c,texture,rect,tint):
	var p = rect.get_center()
	var d = rect.size
	var u = minf(d.x,d.y)
	var wires = Color("93fbed")*tint
	c.draw_texture_rect_region(texture,Rect2(p-d*Vector2(.50,.38),d*Vector2(1,.85)),VANES,Color("a1c3ff")*tint)
	c.draw_texture_rect_region(texture,Rect2(p+d*Vector2(-.26,-.13),d*Vector2(.52,.62)),DRIVE,tint)
	c.draw_texture_rect_region(texture,Rect2(p-d*Vector2(.37,.47),d*Vector2(.74,-.87)),YOKE,tint)
	var a = p+d*Vector2(-.21,-.38)
	var b = p+d*Vector2(.21,-.38)
	var wire = PackedVector2Array([a,a.lerp(b,.35)+Vector2(0,-.055*u),a.lerp(b,.62)+Vector2(0,.045*u),b])
	c.draw_polyline(wire,INK*tint,maxf(2,u*.089),true)
	c.draw_polyline(wire,wires,maxf(1,u*.04),true)
	for tip in [a,b]:
		c.draw_circle(tip,.092*u,INK*tint,true,-1,true)
		c.draw_circle(tip,.074*u,Loot.TINT*tint,true,-1,true)
		c.draw_circle(tip,.046*u,CORE*tint,true,-1,true)
	c.draw_circle(p,.129*u,INK*tint,true,-1,true)
	c.draw_arc(p,.105*u,0,TAU,24,Loot.TINT*tint,maxf(1,u*.021),true)
	c.draw_circle(p,.061*u,wires,true,-1,true)

static func glow(c,p,size,time,options):
	var k = .82 if options.reduced_motion or options.low_flash else .87+.12*sin(time*5)
	if options.low_flash:
		k *= .69
	var center = p+Vector2.UP*size*.38
	var tint = Color(Loot.VOLT,k)
	c.halo(center,size*.68,Color(Loot.VOLT,.65*k))
	for side in [-1,1]:
		var tip = center+Vector2.RIGHT*side*size*.21
		c.halo(tip,size*.34,Color(Loot.TINT,k))
		c.draw_circle(tip,size*.062,Color(CORE,k),true,-1,true)
		c.draw_line(tip,center+Vector2.UP*size*.16,tint,1.85,true)

# Opposing windings carry the current down the cable. Their motion
# depends only on the effect clock, never on the combat random stream.
static func arc(c,start,finish,age,dim=false,still=false):
	var span = start.distance_to(finish)
	if age>=LIFE or span<1:
		return
	var strength = smoothstep(0.0,.72,1.0-age/LIFE)*(.52 if dim else 1.0)
	var tangent = start.direction_to(finish)
	var normal = tangent.orthogonal()
	var phase = .53 if still else age*24
	var n = clampi(ceili(span/9),5,54)
	var one = PackedVector2Array()
	var two = PackedVector2Array()
	for i in n+1:
		var t = float(i)/n
		var p = start.lerp(finish,t)
		var d = normal*sin(phase+t*span*.098)*sin(t*PI)*minf(6.5,span*.055)
		one.append(p+d)
		two.append(p-d)
	c.draw_line(start,finish,Color(INK,strength*.66),5,true)
	c.draw_polyline(one,Color(Loot.TINT,strength*.27),8,true)
	c.draw_polyline(one,Color(Loot.TINT,strength),2.5,true)
	c.draw_polyline(two,Color(Loot.VOLT,strength),2,true)
	c.draw_line(start,finish,Color(CORE,strength*.92),1.6,true)
	for p in [start,finish]:
		c.halo(p,28,Color(Loot.TINT,strength*.61))
		c.draw_circle(p,4.6,Color(CORE,strength),true,-1,true)
		for side in [-1,1]:
			c.draw_line(p+normal*side*6,p+normal*side*13,Color(Loot.VOLT,strength),2,true)
