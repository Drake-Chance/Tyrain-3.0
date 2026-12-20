extends "res://ui/canvas.gd"

const Hull = preload("res://world/airframes.gd")
const Airframe = preload("res://world/kestrel.gd")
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

func ship(p,scale_factor,lean,thrust,model,parts,focus=-1):
	var in_flight = scale_factor<.5
	var idx = Airframe.frame_index(lean) if in_flight else 0
	# The paired exhausts travel with the engine sockets as the hull rolls.
	var socket = Hull.OUTLET[model]
	var jet = Hardware.exhaust(parts[6],model)
	var outlets = [Airframe.project(-socket.x,socket.z,idx),Airframe.project(socket.x,socket.z,idx)]
	scale_factor *= Hull.SPAN[model]
	if in_flight:
		Airframe.paint(self,model,p+Vector2(14,19),lean,336*scale_factor,true)
	draw_set_transform(p,0,Vector2.ONE*scale_factor)
	var flutter = 1+.09*sin(clock*52)+.04*sin(clock*77)
	for x in outlets:
		var y = socket.y
		var exhaust = Vector2(x,y)
		var length = (52 if parts[6] else 22)*flutter*thrust
		halo(exhaust+Vector2.DOWN*17,68,Color(jet,.69))
		poly([x-17,y,x-9,y+22,x,y+length,x+9,y+22,x+17,y],Color(jet,.77))
		poly([x-11,y,x,y+3+length*.78,x+11,y],jet.lightened(.61))
		poly([x-7,y,x,y+1+length*.55,x+7,y],ICE)
	if in_flight:
		Airframe.paint(self,model,Vector2.ZERO,lean,336,false,Hardware.skin(parts))
	else:
		draw_texture_rect(Textures.fetch(Hull.LIVERY[model]),Rect2(-168,-168,336,336),false,Hardware.skin(parts))
	for x in outlets:
		halo(Vector2(x,socket.y+2),32,Color(jet.lightened(.42),.81))
	draw_set_transform(Vector2.ZERO)
	if not in_flight:
		parts = parts.duplicate()
		parts[8] = null
		parts[9] = null
	Hardware.paint(self,parts,model,p,scale_factor,idx,in_flight,focus,clock if not self.options.values.reduced_motion else 0.0)
	Hardware.core(self,self.gear.core,model,p,scale_factor,idx)
