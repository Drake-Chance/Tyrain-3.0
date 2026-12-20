extends RefCounted

# The arrival uses the weapon coordinates used by the simulation. The two
# callouts follow live hardpoints, including when the boss banks to the side.
const Textures = preload("res://world/textures.gd")
const BREAK = 1.6
const END = 2.22
const COLS = 4
const ROWS = 3
var plates = []
var texture
var origin = Vector2.ZERO
var tilt = 0.0
var heat = Color.WHITE

func reset():
	texture = null
	plates.clear()

static func arm(age):
	return smoothstep(.42,1.23,age)

static func cable(game,pod):
	var anchor = pod.host.pos
	var prong = pod.pos
	var axis = anchor.direction_to(prong)
	var normal = axis.orthogonal()
	var color = game.fleet.TINT[pod.design]
	game.draw_line(anchor,prong,game.INK,29,true)
	game.draw_line(anchor,prong,game.STEEL,22,true)
	for side in [-1,1]:
		var pipe = normal*side*7
		game.draw_line(anchor+pipe,prong+pipe,Color("9da3ab"),4,true)
	game.draw_line(anchor,prong,game.INK,9,true)
	var age = pod.host.age
	game.draw_line(anchor,prong,Color(color,.7),3,true)
	var phase = .55 if game.options.values.reduced_motion else fposmod(age*1.65,1.0)
	for i in 4:
		var node = prong.lerp(anchor,(phase+i)*.25)
		game.draw_line(node-axis*4,node+axis*4,game.ICE,3,true)
		game.halo(node,16,Color(color,.6))

static func telemetry(game):
	if game.fleet.stations.is_empty():
		return
	var boss = game.fleet.stations[0].host
	if boss.hp<=0 or boss.pos.y<80 or game.fleet.counter.kind>=0 or game.fleet.counter.open>0:
		return
	var reduced = game.options.values.reduced_motion
	for pod in game.fleet.stations:
		if pod.hp<=0:
			continue
		var side = pod.side
		var tint = game.fleet.TINT[pod.design]
		var p = pod.pos
		var center = 0 if side>0 else PI
		var range_arc = .9 if pod.host.age<3.5 else .68
		var width = 63
		var a = center-range_arc
		var b = center+range_arc
		game.draw_arc(p,width,a,b,23,Color(game.INK,.7),7,true)
		game.draw_arc(p,width,a,lerpf(a,b,float(pod.hp)/pod.max),23,tint,3,true)
		if pod.host.age>3.4:
			continue
		var entry = 1.0 if reduced else smoothstep(.91,1.43,boss.age)*(1-smoothstep(3.05,3.4,boss.age))
		if entry<=.01:
			continue
		var x = clampf(p.x+side*(184+(1-entry)*36),128,1312)
		var y = clampf(p.y+23+maxf(0,170-absf(x-p.x))*.98,167,686)
		var point = Vector2(x,y)
		if point.distance_to(game.pilot)<191:
			continue
		var left = x-92
		var index = int(side>0)
		var chip = game.sector+index
		var color = game.gear.builds.COLOR[chip]
		var rect = Rect2(left,y-37,184,74)
		game.draw_line(p+Vector2(side*57,0),point,Color(tint,entry),2,true)
		game.frame(rect,Color("060f1bf0"),Color(tint,entry))
		game.box(left if side>0 else left+180,y-37,4,74,tint)
		game.gear.builds.icon(game,chip,Vector2(left+34,y),52)
		game.label(left+63,y-4,game.fleet.PODS[game.sector][index],18,game.ICE,true)
		game.label(left+63,y+19,game.gear.builds.NAMES[chip]+" chip",15,color,true)

# Adjacent plates share the same vertices. This keeps the texture continuous
# until the blast and lets each panel tumble around its own center afterward.
static func vertex(i,j):
	var x = (i+.19*sin(i*3.17+j*7.4)) if i>0 and i<COLS else float(i)
	var y = (j+.16*cos(i*5.18-j*2.42)) if j>0 and j<ROWS else float(j)
	return Vector2(x/COLS,y/ROWS)

func split(game,wreck):
	reset()
	origin = wreck.pos
	tilt = wreck.tilt*.31
	var far = wreck.has("planet")
	var design = game.Frontier.ARMADA[wreck.planet] if far else game.CARRIERS[game.sector]
	heat = design[3]
	if game.options.values.reduced_motion:
		return
	texture = game.Frontier.FLEET if far else game.FLEET
	var source = design[0]
	var scale_factor = design[2]/source.size.x
	for j in ROWS:
		for i in COLS:
			var uv = PackedVector2Array()
			var shape = PackedVector2Array()
			var center = Vector2.ZERO
			for v in [vertex(i,j),vertex(i+1,j),vertex(i+1,j+1),vertex(i,j+1)]:
				var pixel = source.position+source.size*v
				var point = (pixel-design[1])*scale_factor
				center += point*.25
				shape.append(point)
				uv.append(pixel)
			for k in shape.size():
				shape[k] -= center
			var n = i+j*COLS
			var spin = sin(2.4*n+1.73)*5.0
			var force = 230+66*cos(n*5.8)+1.6*center.length()
			var velocity = center.normalized().rotated(tilt+spin*.031)*force
			plates.append({"offset":center.rotated(tilt),"v":velocity,"spin":spin,"shape":shape,"uv":uv})

func debris(game,life):
	if life<0 or life>END-BREAK:
		return
	var alpha = 1-smoothstep(.32,.62,life)
	var intensity = .31 if game.options.values.low_flash else .8
	if not game.options.values.reduced_motion:
		var radius = 70+520*(1-exp(-life*3.15))
		game.ring(origin.x,origin.y,radius,Color(heat,alpha*.5*intensity),6)
		game.ring(origin.x,origin.y,radius-13,Color(heat,alpha*.17*intensity),25)
	if not texture:
		return
	var atlas = Textures.fetch(texture)
	var size = Vector2(atlas.get_size())
	for piece in plates:
		var p = origin+piece.offset+piece.v*((1-exp(-1.4*life))/1.4)+Vector2.DOWN*life*48
		var uv = PackedVector2Array()
		for pixel in piece.uv:
			uv.append(pixel/size)
		var spin = tilt+piece.spin*life
		var shade = Color.WHITE.lerp(Color("431910"),minf(1,life*2.0))
		game.draw_set_transform(p,spin)
		game.draw_polygon(piece.shape,PackedColorArray([Color(shade,alpha)]),uv,atlas)
		game.draw_set_transform(Vector2.ZERO)
		var inside = p-piece.offset.normalized().rotated(spin-tilt)*16
		game.halo(inside,34,Color(game.ORANGE,alpha*intensity))
		game.draw_line(inside,inside-piece.v*.059,Color(game.ORANGE,alpha*intensity),2,true)
