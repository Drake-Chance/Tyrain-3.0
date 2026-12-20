extends "res://art.gd"

const Log = preload("res://world/recorder.gd")
const HOT = Color("ff4536")
const MUNITIONS = "res://assets/ordnance.png"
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

func round_art(b,reduced,dim=false):
	var jet = b.guided or b.fx in ["torpedo","seeker"]
	var color = ammo_color(b)
	if not reduced:
		wake(b,color,jet)
		if b.age<.065 and not dim and b.has("origin") and (b.bad or b.channel not in [Log.GUN,Log.MISSILES] or b.has("charged")):
			var heat = (1-b.age/.065)*(.55 if b.bad else .92)
			draw_set_transform(b.origin,Vector2.UP.angle_to(b.v))
			halo(Vector2.ZERO,26*heat,Color(color,heat))
			poly([-3,1,-5,-9,0,-21*heat,5,-9,3,1],Color(ICE,heat))
			draw_set_transform(Vector2.ZERO)
	# All munitions point up in local coordinates. Only the projectile aligns to
	# velocity. The glowing nose and a dark border keep the lethal core legible.
	draw_set_transform(b.pos,Vector2.UP.angle_to(b.v))
	if b.fx in ["larva","spine"]:
		var thick = b.fx=="larva"
		var width = 5 if thick else 3
		poly([0,-13,-width,-1,-width-2,8,0,4,width+2,8,width,-1],INK)
		poly([0,-11,1-width,-1,-width,5,0,1,width,5,width-1,-1],color)
		line(0,-6,0,1,ICE,2)
		if thick:
			halo(Vector2.ZERO,16,Color(color,.88))
			for side in [-1,1]:
				var offset = side*(5+sin(23*b.age)*3)
				line(side*4,0,offset,12,color,1.5)
	elif jet or b.bad:
		var spec = ROUND.get(b.fx,ROUND.rocket if b.guided else ROUND.tracer)
		var dest = Rect2(-spec[1]*.5,spec[1])
		var fore = Vector2(0,dest.position.y+5)
		if jet:
			var y = dest.end.y-3
			var length = 16+4*sin(b.age*55)
			poly([-5,y,0,y+length+5,5,y],Color(color,.64))
			poly([-3,y,0,y+length,3,y],color)
			poly([-2,y,0,y+length*.73,2,y],ICE)
		draw_texture_rect_region(Textures.fetch(MUNITIONS),dest.grow(1.25),spec[0],Color("030712cf"))
		draw_texture_rect_region(Textures.fetch(MUNITIONS),dest,spec[0])
		halo(fore,11+2*sin(31*b.age),Color(color,.84))
		line(0,fore.y-2,0,fore.y+1,Color("fff6d7"),2)
	elif b.fx=="spore":
		draw_set_transform(b.pos,b.age*5 if not reduced else 0)
		poly([-6,-11,6,-11,10,-5,10,5,6,11,-6,11,-10,5,-10,-5],INK)
		for x in [-1,1]:
			line(x*7,-5,x*7,5,Color("77a44e"),3)
		line(-4,-8,4,-8,ICE,2)
		line(-4,8,4,8,STEEL,2)
		line(0,-4,0,4,color,6)
		halo(Vector2.ZERO,16,Color(color,.76))
	elif b.fx in ["needle","slug","buck"]:
		var n = 10 if b.fx=="needle" else 14
		poly([0,-n,-4,-n+8,-4,n,4,n,4,-n+8],INK)
		poly([0,1-n,-3,-n+8,-2,n-2,2,n-2,3,-n+8],Color("91a9bd"))
		line(0,-n+4,0,n-3,color,3)
		line(-1,-n+4,-1,0,Color.WHITE,1)
		halo(Vector2(0,-n+3),10,color)
		line(0,n,0,n+6,color,2)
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
	if b.has("charged"):
		return preload("res://world/charged.gd").COLORS[b.charged]
	if b.get("razor",false):
		return Color("ff9ad2")
	if b.get("feral",false):
		return Color("ffba65")
	if b.fx in ["spore","spine","larva"] or b.get("brood",false):
		return Color("c3ff48")
	if b.guided:
		return Color("ffb04f")
	if b.fx=="repair":
		return GREEN
	if b.fx=="needle":
		return Color("ffe990")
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
