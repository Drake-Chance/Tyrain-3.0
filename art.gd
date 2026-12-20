extends "res://ui/canvas.gd"

const KESTREL = preload("res://assets/kestrel.png")
const Airframe = preload("res://world/kestrel.gd")
var poses
var glow: GradientTexture2D
var clock = 0.0

func init_art():
	if DisplayServer.get_name()!="headless":
		poses = Airframe.new()
		add_child(poses)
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

func ship(p,scale_factor,lean=0.0,thrust=1.0):
	var in_flight = scale_factor<.5 and poses!=null
	var idx = Airframe.frame_index(lean) if in_flight else 0
	# The paired exhausts travel with the engine sockets as the hull rolls.
	var outlets = [Airframe.project(-23,6,idx),Airframe.project(23,6,idx)]
	if in_flight:
		poses.paint(self,p+Vector2(14,19),lean,336*scale_factor,true)
	draw_set_transform(p,0,Vector2.ONE*scale_factor)
	var flutter = 1+.09*sin(clock*52)+.04*sin(clock*77)
	for x in outlets:
		var exhaust = Vector2(x,146)
		var length = 52*flutter*thrust
		halo(exhaust+Vector2.DOWN*17,68,Color("1f81ffb0"))
		poly([x-17,146,x-9,168,x,146+length,x+9,168,x+17,146],Color("0d8bffaf"))
		poly([x-11,146,x,149+length*.78,x+11,146],AQUA)
		poly([x-7,146,x,147+length*.55,x+7,146],ICE)
	if in_flight:
		poses.paint(self,Vector2.ZERO,lean,336)
	else:
		draw_texture_rect(KESTREL,Rect2(-168,-168,336,336),false)
	for x in outlets:
		halo(Vector2(x,148),32,Color("63e6ffcf"))
	draw_set_transform(Vector2.ZERO)
