extends RefCounted

const Panels = preload("res://ui/wing_panels.gd")
const Textures = preload("res://world/textures.gd")
const ART = ["res://assets/engines.png","res://assets/auxiliary.png","res://assets/hardpoints.png"]
const COLORS = Panels.COLORS
const INK = Color("040d1c")
const WHITE = Color("f5fdff")
const DRIVE = [0,Rect2(0,0,362,362)]
const TWIN = [0,Rect2(362,0,362,362)]
const DART = [0,Rect2(111,724,140,362)]
const MEDIC = [0,Rect2(362,724,362,362)]
const TENDER = [1,Rect2(512,0,512,512)]
const RAIL = [2,Rect2(362,0,362,362)]
const SCOPE = [2,Rect2(0,724,362,362)]
const LASER = [2,Rect2(0,0,362,362)]

static func piece(c,basis,id,size,tint):
	c.draw_set_transform_matrix(basis)
	c.draw_texture_rect_region(Textures.fetch(ART[id[0]]),Rect2(-size*.5,size),id[1].grow(-3),tint)

static func chassis(c,basis,index,grade,tint):
	c.draw_set_transform_matrix(basis)
	c.draw_mesh(Panels.plate(index,grade),null,Transform2D.IDENTITY,tint)
	match index:
		0:
			for side in [-1,1]:
				var gun = basis.translated_local(Vector2(side*19,-7))
				piece(c,gun,LASER,Vector2(27,50+grade*5),tint)
				var drive = basis.translated_local(Vector2(side*12,28))
				piece(c,drive,DRIVE,Vector2(40,43),tint)
			piece(c,basis.translated_local(Vector2(0,-3)),DART,Vector2(32,112),tint)
		1:
			piece(c,basis.translated_local(Vector2(0,1)).rotated_local(PI),TENDER,Vector2(63,126),tint)
			for side in [-1,1]:
				var pod = basis.translated_local(Vector2(side*33,-5))
				piece(c,pod,SCOPE,Vector2.ONE*30,tint*Color("80fada"))
			piece(c,basis,MEDIC,Vector2(62,85),tint)
		2:
			piece(c,basis.translated_local(Vector2(0,19)),TWIN,Vector2(79,67),tint)
			piece(c,basis.translated_local(Vector2(0,-9)),RAIL,Vector2(79,91),tint)
			for side in [-1,1]:
				piece(c,basis.translated_local(Vector2(side*23,-12)),DRIVE,Vector2(23,57),tint*Color("ffb981"))
	c.draw_set_transform_matrix(basis)
	c.draw_mesh(Panels.bridge(index),null,Transform2D.IDENTITY,tint)

static func model(c,p,width,index,grade=0,angle=0,tint=Color.WHITE):
	var basis = Transform2D(angle,p).scaled_local(Vector2.ONE*(width*.01))
	chassis(c,basis,index,grade,tint)
	c.draw_set_transform(Vector2.ZERO)
