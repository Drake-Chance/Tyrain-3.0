extends RefCounted

const Cast = preload("res://ui/foundry_castings.gd")
const Textures = preload("res://world/textures.gd")
const ART = ["res://assets/engines.png","res://assets/powerplants.png","res://assets/artillery.png"]
const COLORS = Cast.COLORS
const INK = Cast.INK
const PALE = Color("fff7e2")
const SHADOW = Color("020612c9")
const ENGINE = [0,Rect2(89,0,184,362)]
const GRIP = [0,Rect2(362,362,362,362)]
const JOINT = [0,Rect2(724,362,362,362)]
const PISTON = [1,Rect2(362,0,362,362)]
const FRAME = [1,Rect2(362,724,362,362)]
const WHEEL = [1,Rect2(0,0,362,362)]
const GLASS = [1,Rect2(724,362,362,362)]
const DART = [2,Rect2(129,0,191,443)]
const CANNON = [2,Rect2(0,443,443,443)]
const LIGHT = [Vector2(0,-8),Vector2(0,-6)]

static func part(c,basis,id,size,tint):
	c.draw_set_transform_matrix(basis)
	c.draw_texture_rect_region(Textures.fetch(ART[id[0]]),Rect2(-size*.5,size),id[1].grow(-2),tint)

static func plate(c,basis,i,side,tint):
	c.draw_set_transform_matrix(basis)
	c.draw_mesh(Cast.plate(i,side),null,Transform2D.IDENTITY,tint)

static func motor(side):
	return Vector2(side*15,-51)

static func mallet(k,vent,rush):
	return 36-13*k*k+6*vent+7*rush

static func turret(side,k,vent):
	var angle = -.12*side*(1-k)+.48*side*vent
	return Transform2D(angle,Vector2(side*(35+4*vent-3*k),9+12*k+11*vent))

static func hammer(c,basis,k,t,vent,red,rush,tint):
	var y = mallet(k,vent,rush)
	for side in [-1,1]:
		var x = side*(33+6*vent)
		var center = Vector2(x,-12)
		c.draw_set_transform_matrix(basis)
		var end = Vector2(x,y+5)
		c.draw_line(center,end,INK*tint,20,true)
		c.draw_line(center,end,Cast.STEEL*tint,14,true)
		c.draw_line(center-Vector2(3,0),end-Vector2(3,0),Cast.ALLOY*tint,4,true)
		c.draw_line(end-Vector2(0,20),end+Vector2(0,4),INK*tint,22,true)
		c.draw_line(end-Vector2(0,18),end,Cast.GOLD*tint,17,true)
		var block = basis.translated_local(center).rotated_local(PI)
		part(c,block,PISTON,Vector2(32,52),tint)
		var arm = basis.translated_local(Vector2(x+side*6,-10)).rotated_local(-side*(.28+.23*red))
		part(c,arm,GRIP,Vector2(43,64),tint)
		plate(c,basis.translated_local(Vector2(4*side*vent,y)),2,side,tint)
		var gun = basis.translated_local(Vector2(side*(25+8*vent),-13))
		part(c,gun.rotated_local(PI),DART,Vector2(23,60),tint)
	var core = basis.translated_local(LIGHT[0]).rotated_local(t*.44)
	part(c,core,GLASS,Vector2.ONE*(53-5*vent),tint)

static func anvil(c,basis,k,t,vent,red,tint):
	for side in [-1,1]:
		var cheek = basis.translated_local(Vector2(side*(8*vent+2*red),-6*k))
		plate(c,cheek,3,side,tint)
		var b = basis*turret(side,k,vent)
		part(c,b.rotated_local(PI),CANNON,Vector2(56,78),tint*Color("9cfaff"))
		c.draw_set_transform_matrix(b)
		for slot in [-1,1]:
			var tip = Vector2(6.6*slot,37)
			c.draw_line(tip-Vector2(0,5),tip,Color("8cecff")*tint,2.3,true)
	part(c,basis.translated_local(Vector2(0,22)),JOINT,Vector2(44,65),tint*Color("9bdcff"))
	var core = basis.translated_local(LIGHT[1]).rotated_local(-t*.51)
	part(c,core,WHEEL,Vector2.ONE*(55-7*vent),tint)

static func rig(c,basis,i,k,t,vent,red,rush,tint):
	for side in [-1,1]:
		plate(c,basis,i,side,tint)
		var nozzle = basis.translated_local(motor(side)+Vector2(0,21))
		part(c,nozzle.rotated_local(PI),ENGINE,Vector2(25,52),tint)
	part(c,basis.translated_local(Vector2(0,-4)),FRAME,Vector2(47,74),tint)
	if i==0:
		hammer(c,basis,k,t,vent,red,rush,tint)
	else:
		anvil(c,basis,k,t,vent,red,tint)
	c.draw_set_transform_matrix(basis)
	var light = LIGHT[i]
	c.draw_circle(light,10,INK*tint,true,-1,true)
	c.draw_circle(light,8,Cast.DARK[i]*tint,true,-1,true)
	c.draw_circle(light-Vector2.ONE,6,COLORS[i]*tint,true,-1,true)
	c.draw_circle(light-Vector2(2,3),2.7,PALE*tint,true,-1,true)
	for a in 3:
		var angle = TAU*a/3.+t
		c.draw_arc(light,11,angle,angle+1.4,9,PALE*tint,1.5,true)
	c.draw_set_transform(Vector2.ZERO)

static func shadow(c,basis,i,k,tint):
	for side in [-1,1]:
		plate(c,basis,i,side,tint)
		var weight = Vector2(0,mallet(k,0,0) if not i else 0)
		plate(c,basis.translated_local(weight),2+i,side,tint)
		if i:
			part(c,(basis*turret(side,k,0)).rotated_local(PI),CANNON,Vector2(56,78),tint)
	c.draw_set_transform(Vector2.ZERO)
