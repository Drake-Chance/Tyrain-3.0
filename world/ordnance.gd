extends "res://art.gd"

const HOT = Color("ff4536")
const MUNITIONS = preload("res://assets/ordnance.png")
const ROUND = {
	"tracer":[Rect2(39,72,137,840),Vector2(11,29)],
	"torpedo":[Rect2(237,52,263,874),Vector2(21,42)],
	"shard":[Rect2(539,62,181,864),Vector2(15,31)],
	"flak":[Rect2(770,42,231,879),Vector2(17,27)],
	"seeker":[Rect2(1031,91,243,826),Vector2(22,39)],
	"rocket":[Rect2(1313,56,208,871),Vector2(16,34)],
	"bomb":[Rect2(1313,56,208,871),Vector2(22,42)]
}
const INDIGO = Color("b683ff")
const PLASMA = Color("49eeff")

func round_art(b,reduced):
	var jet = b.guided or b.fx in ["torpedo","seeker"]
	var color = ammo_color(b)
	if not reduced:
		wake(b,color,jet)
	# All munitions point up in local coordinates. Only the projectile aligns to
	# velocity. The glowing nose and a dark border keep the lethal core legible.
	draw_set_transform(b.pos,Vector2.UP.angle_to(b.v))
	if jet or b.bad:
		var spec = ROUND.get(b.fx,ROUND.rocket if b.guided else ROUND.tracer)
		var dest = Rect2(-spec[1]*.5,spec[1])
		var fore = Vector2(0,dest.position.y+5)
		if jet:
			var y = dest.end.y-3
			var length = 16+4*sin(b.age*55)
			poly([-5,y,0,y+length+5,5,y],Color(color,.64))
			poly([-3,y,0,y+length,3,y],color)
			poly([-2,y,0,y+length*.73,2,y],ICE)
		draw_texture_rect_region(MUNITIONS,dest.grow(1.25),spec[0],Color("030712cf"))
		draw_texture_rect_region(MUNITIONS,dest,spec[0])
		halo(fore,11+2*sin(31*b.age),Color(color,.84))
		line(0,fore.y-2,0,fore.y+1,Color("fff6d7"),2)
	else:
		var length = 12 if b.fx=="pellet" else 23
		poly([0,-11,-5,-1,-3,length,0,length+8,3,length,5,-1],Color(color,.6))
		line(0,-6,0,length,color,5)
		line(0,-6,0,length-3,ICE,2.5)
		if b.fx=="arc":
			for side in [-1,1]:
				var points = [Vector2(0,-8),Vector2(9*side,1),Vector2(5*side,9),Vector2(7*side,14),Vector2(0,20)]
				draw_polyline(PackedVector2Array(points),INDIGO,2,true)
	draw_set_transform(Vector2.ZERO)

func ammo_color(b):
	if b.bad:
		return Color("ff298a") if b.fx=="shard" else Color("ff8c35") if b.fx=="flak" else HOT
	if b.guided:
		return Color("ffb04f")
	if b.fx=="arc":
		return INDIGO
	if b.fx=="drone":
		return Color("8dff95")
	return GREEN if b.crit else PLASMA

func wake(b,color,jet):
	var alpha = .72
	var p = b.pos
	var width = 8.0 if jet else 4.0
	for i in range(b.tail.size()-1,-1,-1):
		var q = b.tail[i]
		draw_line(p,q,Color(color,alpha),width,true)
		if jet:
			var haze = Color("7d8a9a") if b.guided else Color("d2907d")
			draw_circle(q,3.3+8*(.7-alpha),Color(haze,alpha*.42))
		width = maxf(.65,width*.82)
		alpha *= .72
		p = q
	halo(b.pos,24 if b.bad else 18,Color(color,.77))
