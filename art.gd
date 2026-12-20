extends "res://ui/canvas.gd"

const KESTREL = preload("res://assets/kestrel.png")
var glow: GradientTexture2D
var clock = 0.0

func init_art():
	glow = GradientTexture2D.new()
	glow.width = 128
	glow.height = 128
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0,0.23,0.6,1])
	glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.53),Color(1,1,1,.12),Color.TRANSPARENT])

func halo(p, radius, tint):
	draw_texture_rect(glow,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,tint)

func ship(p, scale_factor, tilt=0.0, thrust=1.0):
	draw_set_transform(p,tilt,Vector2.ONE*scale_factor)
	var flutter = 1+.09*sin(clock*52)+.04*sin(clock*77)
	for x in [-23,23]:
		var exhaust = Vector2(x,146)
		var length = 52*flutter*thrust
		halo(exhaust+Vector2.DOWN*17,68,Color("1f81ffb0"))
		poly([x-17,146,x-9,168,x,146+length,x+9,168,x+17,146],Color("0d8bffaf"))
		poly([x-11,146,x,149+length*.78,x+11,146],AQUA)
		poly([x-7,146,x,147+length*.55,x+7,146],ICE)
	draw_texture_rect(KESTREL,Rect2(-168,-168,336,336),false)
	for x in [-23,23]:
		halo(Vector2(x,148),32,Color("63e6ffcf"))
	draw_set_transform(Vector2.ZERO)

func icon(item, center, size, tint):
	draw_set_transform(center,0,Vector2.ONE*(size/48.0))
	var shadow = tint.darkened(.56)
	var mid = tint.darkened(.2)
	var bright = tint.lightened(.46)
	var n = item.model
	match item.slot:
		0:
			draw_set_transform(center,PI/4,Vector2.ONE*(size/48.0))
			for i in n+1:
				var x = i*10-5*n
				box(x-4,-22,8,30,shadow)
				box(x-3,-23,5,27,bright)
				box(x-4,-21,8,5,mid)
				box(x-1,-16,3,15,STEEL)
			poly([-13,-3,10,-8,14,10,5,20,-9,17],mid)
			poly([-13,-3,0,-6,-3,13,-9,17],bright)
			box(-1,-1,10,12,INK)
			for i in 3:
				box(1,i*4,6,2,tint)
		1:
			for i in 2+n%2:
				var x = i*14-7*(1+n%2)
				var y = i%2*6-3
				poly([x-6,y+15,x-5,y-9,x,y-19,x+5,y-9,x+6,y+15],mid)
				box(x-4,y-7,5,16,bright)
				box(x-5,y+11,11,4,shadow)
				box(x-3,y+17,7,3,tint)
		2:
			ring(0,0,16,mid,4)
			ring(0,0,8,bright,2)
			draw_circle(Vector2.ZERO,3+n,tint)
			for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				draw_line(d*12,d*22,bright,3)
		3:
			for j in 6:
				draw_set_transform(center,j*PI/3,Vector2.ONE*(size/48.0))
				poly([-10,-18,0,-23,10,-18,5,-10,-5,-10],mid)
				line(-9,-18,0,-22,bright,2)
			draw_circle(Vector2.ZERO,8,tint)
			draw_circle(Vector2.ZERO,4+n,ICE)
		4:
			for k in 3:
				draw_set_transform(center,0,Vector2.ONE*(size/48.0)*(1-k*.22))
				poly([0,-21,19,-14,16,6,0,22,-16,6,-19,-14],[bright,shadow,mid][k])
			poly([0,-11,9,-7,8,3,0,12],bright)
		5:
			for j in 3:
				var y = j*10-14
				poly([-19,y,0,y-6,19,y,16,y+9,0,y+15,-16,y+9],shadow)
				poly([-19,y,0,y-6,19,y,16,y+5,0,y+10,-16,y+5],mid)
				poly([-19,y,0,y-6,0,y+10,-16,y+5],bright)
		6:
			for x in [-10,10]:
				poly([x-8,11,x-6,-12,x,-21,x+6,-12,x+8,11],mid)
				box(x-4,-10,5,15,bright)
				box(x-8,5,16,4,shadow)
				poly([x-5,12,x,23,x+5,12],bright)
		7:
			draw_arc(Vector2.ZERO,14,0,PI,22,mid,10,true)
			for x in [-14,14]:
				box(x-5,-17,10,19,tint)
				box(x-5,-17,10,6,bright)
			poly([0,-15,5,-6,0,3,-5,-6],bright)
	draw_set_transform(Vector2.ZERO)
