extends RefCounted

const Textures = preload("res://world/textures.gd")
const ATLAS = "res://assets/burn.png"
const MAX_BURSTS = 60
const MAX_MARKS = 40
var burns = []
var marks = []
var angle = 0.0
var age = 1.0
var contact = ""

func reset():
	burns.clear()
	marks.clear()
	age = 1.0
	contact = ""

func react(normal,kind):
	angle = normal.angle() if normal.length_squared()>.001 else -PI/2
	age = 0
	contact = kind

# Use the physics clock for secondary blasts and never roll the combat RNG.
# A surface hit remains attached to its site as the camera passes overhead.
func detonate(pos,radius,site=null,chain=false):
	var primary = clampf(radius*1.63,54,485)
	ignite(pos,primary,site,0.0)
	if chain:
		for i in 3 if radius>=100 or (site and site.kind=="fuel") else 2:
			var offset = Vector2.from_angle(i*2.4+pos.x*.017)*primary*(.22-.037*i)
			ignite(pos+offset,primary*(.43+.16*i),site,.075+i*.086)

func ignite(pos,width,site,delay):
	if burns.size()>=MAX_BURSTS:
		burns.pop_front()
	burns.append({"p":pos,"origin":site.pos if site else pos,"site":site,"age":-delay,
		"life":.36+minf(.38,width*.0016),"width":width,"angle":fmod(pos.x+pos.y*.1,TAU)})

func center(fire):
	if fire.site:
		return fire.p+(fire.site.pos-fire.origin)
	return fire.p+Vector2.DOWN*fire.age*49

func impact(pos,axis,critical):
	if marks.size()>=MAX_MARKS:
		marks.pop_front()
	marks.append({"p":pos,"direction":axis.angle(),"power":1.38 if critical else 1.0,"age":0.0})

func tick(game,dt):
	age += dt
	for i in range(burns.size()-1,-1,-1):
		var f = burns[i]
		var pending = f.age<0
		f.age += dt
		if f.age>=f.life:
			burns.remove_at(i)
		elif pending and f.age>=0:
			game.sfx("aftershock",center(f).x)
	for i in range(marks.size()-1,-1,-1):
		marks[i].age += dt
		if marks[i].age>=.13:
			marks.remove_at(i)

func draw(game):
	var subdued = game.options.values.low_flash
	var still = game.options.values.reduced_motion
	var cell = Textures.fetch(ATLAS).get_size()/Vector2(4,3)
	for fire in burns:
		if fire.age<0:
			continue
		var t = fire.age/fire.life
		var point = center(fire)
		# Fast initial shock front, slower billow, then lingering soot.
		var phase = minf(11,12*pow(t,.71))
		var size = fire.width
		if not still:
			size *= .84+.34*t
		else:
			phase = 4 if t<.42 else 8
		if not subdued and t<.45:
			game.halo(point,size*.85,Color(game.ORANGE,.73*(1-t/.45)))
			if not still:
				game.ring(point.x,point.y,size*.87*sqrt(t),Color("ffe7bb",.58-t/.77),4-5*t)
		var alpha = (1.0-smoothstep(.47,1.0,t))*(.49 if subdued else .91)
		game.draw_set_transform(point,fire.angle)
		var target = Rect2(Vector2.ONE*-size*.5,Vector2.ONE*size)
		var index = int(phase)
		var corner = Vector2(index%4,floori(index/4.0))*cell
		game.draw_texture_rect_region(Textures.fetch(ATLAS),target,Rect2(corner+Vector2.ONE*4,cell-Vector2.ONE*8),Color(Color.WHITE,alpha))
	game.draw_set_transform(Vector2.ZERO)

func draw_marks(game):
	if not game.options.values.low_flash:
		for mark in marks:
			var life = 1-mark.age/.13
			game.draw_set_transform(mark.p,mark.direction,Vector2.ONE*mark.power)
			game.halo(Vector2.ZERO,24*life,Color(game.AQUA,.75*life))
			for d in [-1,1]:
				var y = d*(18-8*life)
				game.poly([-3,0,0,y,1,0],Color(game.ICE,life))
			game.draw_circle(Vector2.ZERO,4*life,Color("fffad5",life))
	game.draw_set_transform(Vector2.ZERO)

func shield_art(game):
	if age>=.43 or contact=="":
		return
	var still = game.options.values.reduced_motion
	var t = age/.43
	var alpha = (1-t*t)*(.64 if game.options.values.low_flash else 1.0)
	var p = game.pilot
	var broken = contact=="fracture"
	var tint = game.RED if contact=="hit" else game.ORANGE if broken else game.AQUA
	var r = 45 if still else 45+sqrt(t)*(15 if broken else 3)
	var span = .75 if still else .38+1.4*sqrt(t)
	for i in range(-5,6):
		var intensity = alpha*(1-.157*abs(i))
		var a = angle+i*span*.19
		var q = Vector2.from_angle(a)
		var distance = r + (i%3*7*t if broken and not still else 0.0)
		game.draw_arc(p,distance,a-span*.084,a+span*.084,5,Color(tint,intensity),5,true)
		game.draw_arc(p,distance-4,a-span*.09,a+span*.09,4,Color(game.ICE,intensity),1.6,true)
		if not game.options.values.low_flash:
			game.halo(p+q*distance,19,Color(tint,intensity*.38))
