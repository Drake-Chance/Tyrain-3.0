extends Node2D

const ICE = Color("e8f4ff")
const DIM = Color("8fa8bf")
const ORANGE = Color("ff8846")
const AQUA = Color("60e1ff")
const GREEN = Color("60edb9")
const RED = Color("ff6764")
const INK = Color("06101c")
const STEEL = Color("364c64")
const SILVER = Color("93adc7")
const PEARL = Color("dce6ed")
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

func poly(coords, tint):
	var points = PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(points,tint)

func box(x,y,w,h,tint):
	draw_rect(Rect2(x,y,w,h),tint)

func line(x,y,u,v,tint,width=1):
	draw_line(Vector2(x,y),Vector2(u,v),tint,width,true)

func ring(x,y,r,tint,width=1):
	draw_arc(Vector2(x,y),r,0,TAU,80,tint,width,true)

func ship(p, scale_factor, tilt=0.0, thrust=1.0):
	# Each hull panel is mirrored across the keel.
	for side in [-1,1]:
		draw_set_transform(p,tilt,Vector2(side,1)*scale_factor)
		var flame = (36+6*sin(clock*35))*thrust
		for x in [19,62]:
			var y = 124 if x==19 else 91
			halo(Vector2(x,y+6),47,Color("149cff97"))
			poly([x-10,y,x,y+flame,x+10,y],Color("18bfff"))
			poly([x-6,y,x,y+flame*.65,x+6,y],Color("d9ffff"))
			box(x-12,y-16,24,16,INK)
			box(x-11,y-3,22,4,AQUA)
		# swept foil and split wing tips
		poly([21,-71,91,17,141,55,154,104,85,78,35,93],Color("121e32"))
		poly([37,-40,135,47,149,93,104,66,88,68,62,40],STEEL)
		poly([51,-29,138,45,148,84,94,44],PEARL)
		poly([80,10,138,46,148,84,129,67],SILVER)
		poly([95,9,133,41,142,66,112,40],ORANGE)
		poly([100,2,117,18,124,40,109,28],Color("ffbb72"))
		poly([76,22,130,73,91,58],INK)
		poly([137,31,145,39,157,105,149,91],SILVER)
		box(143,45,3,10,AQUA)
		# wing-mounted cannons
		poly([53,-66,61,-86,68,-65,70,-13,79,2,78,66,71,90,49,90,42,16],INK)
		box(58,-77,6,57,SILVER)
		box(60,-83,3,19,AQUA)
		poly([48,-8,57,-54,67,-47,74,-4,73,60,61,78,48,55],Color("576e88"))
		poly([60,-53,69,-35,75,22,62,37],PEARL)
		poly([48,-5,60,-53,62,37,50,20],SILVER)
		poly([48,-5,60,-27,73,-5,74,11,60,-12,48,10],ORANGE)
		for j in 5:
			line(55,37+j*6,69,31+j*6,INK,3)
		box(53,74,18,4,STEEL)
		# engine cluster
		poly([0,-158,19,-117,30,-42,48,-4,45,71,35,123,6,123,0,96],Color("111d31"))
		poly([9,51,43,1,38,91,28,112,10,112],STEEL)
		poly([29,22,47,-9,42,63,28,97],PEARL)
		poly([30,42,46,16,44,42,29,68],ORANGE)
		for j in 4:
			box(9,83+j*8,19,4,INK)
		# nose, spine and canopy
		poly([0,-174,15,-125,29,-38,39,-5,29,44,0,93],SILVER if side==1 else PEARL)
		poly([0,-174,8,-131,6,-95,0,-74],Color("ff7739"))
		poly([8,-131,16,-102,25,-47,13,-69],STEEL)
		poly([0,-96,19,-48,21,-3,0,35],INK)
		poly([0,-85,14,-44,15,-6,0,17],Color("18709c") if side==1 else Color("43d7ff"))
		poly([0,-61,12,-37,14,-6,0,14],Color("072a4c"))
		poly([0,-30,12,-13,0,3],Color("115982"))
		line(14,-45,15,-10,AQUA,2)
		poly([18,3,29,-21,28,30,5,68],STEEL)
		poly([0,38,13,21,6,66,0,79],ORANGE)
		line(26,-36,32,-13,ICE,2)
		line(5,87,4,113,AQUA,2)
		halo(Vector2(61,-78),12,Color("55e7ff99"))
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
