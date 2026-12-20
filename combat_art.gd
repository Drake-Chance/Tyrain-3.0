extends "res://art.gd"

const WORLDS = [preload("res://assets/orbit.webp"),preload("res://assets/fault.webp"),preload("res://assets/city.webp")]
const ACCENTS = [Color("51caff"),Color("fca74c"),Color("3df7d0")]

func draw_world(zone,time,p):
	var height = 2256
	var scroll = fposmod(time*[42,84,107][zone],height)
	var x = -32+(720-p.x)*.042
	for i in [-1,0]:
		draw_texture_rect(WORLDS[zone],Rect2(x,scroll+i*height,1504,height),false)
	# Faster structures and debris move independently of the terrain.
	var near_scroll = time*(141+zone*25)
	for i in 16:
		var j = (i*317)%16
		var y = fposmod(i*278+near_scroll,4448)-370
		if y < -310 or y > 1230:
			continue
		var side = 1 if i%2==0 else -1
		var pos = Vector2(720+side*(527+158*cos(i*7.6))+(720-p.x)*.12,y)
		var size = .45+fmod(j*.41,.8)
		if zone==1 or (zone==0 and i%3!=0):
			rock(pos,size,time*.09*side+i,zone)
		else:
			outpost(pos,size,side,zone,time)
	for i in 134:
		var speed = 86+i%7*33
		var point = Vector2(fposmod(i*283+(720-p.x)*speed*.0003,1440), fposmod(i*157+time*speed,900))
		var tint = ACCENTS[zone].lightened(.48) if i%5==0 else ACCENTS[zone]
		draw_line(point,point+Vector2(0,1+i%5),Color(tint,.45),1.1)
		if i%9==0:
			halo(point,6,Color(tint,.65))

func rock(pos,k,rotation,zone):
	draw_set_transform(pos,rotation,Vector2.ONE*k)
	var dark = Color("10192a") if zone==0 else Color("241724")
	var lit = Color("465978") if zone==0 else Color("885139")
	poly([-108,-13,-51,-91,19,-101,82,-48,98,19,54,57,-4,110,-85,77],dark)
	poly([-108,-13,-51,-91,19,-101,-11,-44,-78,0,-85,77],lit)
	poly([-51,-91,19,-101,82,-48,42,-60,-21,-65],lit.lightened(.1))
	poly([-78,0,-11,-44,71,-40,36,-12,-32,19,-85,77],lit.darkened(.41))
	poly([-21,69,36,-12,82,-48,98,19,54,57],dark.lightened(.05))
	poly([-108,-13,-51,-91,-60,-47],lit.darkened(.25))
	poly([-11,-44,19,-101,42,-60],lit.darkened(.34))
	poly([-85,77,-32,19,-21,69,-4,110],lit.darkened(.55))
	for i in 3:
		var u = -51+43*i
		var v = -23+(i%2)*50
		draw_circle(Vector2(u,v),17-i*3,lit.darkened(.3))
		draw_circle(Vector2(u-3,v-3),16-i*3,dark)
	draw_set_transform(Vector2.ZERO)

func outpost(pos,k,side,zone,time):
	draw_set_transform(pos,side*.22,Vector2.ONE*k)
	var lights = ACCENTS[zone]
	var plates = Color("253753") if zone==0 else Color("1d484e")
	var shadow = Color("0b1424")
	for d in [-1,1]:
		box(-48,72*d-119,96,238,shadow)
		box(-22,132*d-83,44,166,plates)
		for n in 3:
			box(-53,(103+n*32)*d-10,106,21,shadow)
			box(-38,(103+n*32)*d-8,76,10,plates)
			box(-6,(103+n*32)*d-5,12,3,lights)
		if zone==0:
			box(d*168-76,-27,152,54,shadow)
			for j in 5:
				box(d*(108+j*29)-11,-66,23,132,plates)
				for h in 8:
					box(d*(108+j*29)-10,-61+16*h,20,12,Color("16244a"))
			box(d*228,-72,4,144,lights.darkened(.55))
		else:
			box(d*83-31,-55,62,110,shadow)
			for j in 9:
				box(d*83-27,-50+12*j,54,8,plates)
				box(d*83-19,-50+12*j,6,3,lights.darkened(.4))
	draw_circle(Vector2.ZERO,109,shadow)
	ring(0,0,96,plates,12)
	ring(0,0,74,plates,18)
	for i in 8:
		var a = i*PI/4+time*.085
		draw_arc(Vector2.ZERO,86,a,a+.59,12,lights.darkened(.5),3,true)
		draw_line(Vector2.from_angle(a)*56,Vector2.from_angle(a)*106,shadow,8)
	draw_circle(Vector2.ZERO,41,plates)
	ring(0,0,31,shadow,7)
	ring(0,0,22,lights.darkened(.24),2)
	halo(Vector2.ZERO,49,Color(lights,.38))
	draw_set_transform(Vector2.ZERO)

func enemy_art(e,zone):
	var kind = e.kind
	var color = {"dart":Color("ff5265"),"rail":Color("ef6cff"),"heavy":ORANGE,
		"weaver":Color("fa527c"),"dive":Color("ffcd54"),"boss":Color("fc5374"),"ace":Color("f5a45b")}[kind]
	var c = ICE if e.flash>0 else color
	var armor = [Color("886484"),Color("97523e"),Color("75549a")][zone]
	var dark = Color("241831")
	var p = e.pos
	var k = e.radius/25.0
	halo(p,e.radius*1.9,Color(color,.33))
	if e.elite:
		flagship(e,c,armor,zone)
	else:
		if kind=="dive" and not e.locked and p.y>=192:
			ring(p.x,p.y,24+e.cd*26,ORANGE,2)
		for side in [-1,1]:
			draw_set_transform(p,e.tilt,Vector2(k*side,k))
			halo(Vector2(10,-18),14,Color(color,.8))
			poly([5,-14,10,-31,15,-13],c)
			poly([0,-21,17,-13,23,7,14,22,10,7,0,15],dark)
			poly([4,-17,16,-9,19,5,12,11],c)
			match kind:
				"weaver":
					poly([9,-9,35,-22,24,2,18,10],armor)
					poly([13,-3,34,-21,26,-5,18,9],c)
				"dive":
					poly([1,35,12,-2,21,-23,7,-18],c)
					poly([3,25,15,-16,22,-24,16,4],armor)
				"heavy":
					poly([9,-13,19,-21,30,-10,31,12,18,24,14,9],dark)
					poly([12,-9,21,-19,29,-10,25,8,14,14],armor)
					box(16,-7,10,8,c)
					box(19,8,4,12,SILVER)
				"rail":
					poly([6,-10,29,-24,29,8,9,25],armor)
					box(12,-13,9,31,dark)
					box(15,-11,3,24,c)
					box(4,12,5,21,c)
				_:
					poly([10,-5,27,-21,22,8,12,16],c)
					poly([13,5,23,-11,19,7,11,15],armor)
			poly([0,-25,12,-7,0,16],armor)
			poly([0,-15,6,-3,0,8],dark)
			box(0,-5,5,6,Color("fff7ac"))
	draw_set_transform(Vector2.ZERO)
	if e.hp<e.max and not e.elite:
		box(p.x-e.radius,p.y-e.radius-10,e.radius*2,4,INK)
		box(p.x-e.radius,p.y-e.radius-10,e.radius*2*e.hp/e.max,4,c)

func flagship(e,c,armor,zone):
	var k = e.radius/90.0
	var dark = Color("241931")
	var steel = Color("b6a6bf")
	for d in [-1,1]:
		draw_set_transform(e.pos,e.tilt*.27,Vector2(k*d,k))
		for x in [30,71,100]:
			halo(Vector2(x,-61),54,Color(c,.82))
			poly([x-10,-43,x,-88+9*sin(clock*20+x),x+10,-43],c)
			box(x-12,-55,24,13,dark)
		match zone:
			0:
				poly([40,-25,105,-52,171,-29,146,9,94,56,51,44],dark)
				poly([101,-39,170,-29,110,8,82,6],armor)
				poly([84,22,149,-3,102,42,66,43],steel)
				poly([107,-30,167,-30,139,-18],c)
			1:
				poly([43,-42,117,-57,150,4,142,95,101,66,53,14],dark)
				poly([70,-26,110,-52,143,1,127,55,93,31],armor)
				poly([92,11,149,9,140,90,119,40],c)
				box(110,-17,24,20,ORANGE)
			2:
				poly([31,-37,170,-94,135,-5,165,39,67,34],dark)
				poly([44,-26,166,-90,116,-10,159,35,80,10],armor)
				poly([81,-21,159,-81,97,-13],c)
				poly([88,2,138,14,153,31,79,16],steel)
		poly([0,-81,42,-62,86,-23,66,56,22,83,0,72],dark)
		poly([0,-80,36,-59,54,-20,28,3,0,-24],armor)
		poly([17,-69,34,-49,44,-21,21,-43],steel)
		poly([46,-46,82,-39,72,24,37,57,56,-15],c)
		poly([32,34,76,14,42,66,9,80],armor)
		box(75,-16,20,66,dark)
		box(79,-8,11,48,armor)
		box(81,25,7,21,c)
		for j in 4:
			box(53,-22+j*8,17,4,dark)
		line(9,53,22,39,c,3)
	draw_set_transform(e.pos,clock*.5,Vector2.ONE*k)
	draw_circle(Vector2.ZERO,42,dark)
	for i in 6:
		draw_arc(Vector2.ZERO,35,i*PI/3,i*PI/3+.78,12,c,6,true)
	halo(Vector2.ZERO,52,c)
	draw_circle(Vector2.ZERO,19+sin(clock*8)*3,c)
	draw_circle(Vector2.ZERO,10,ICE)
	draw_set_transform(Vector2.ZERO)

func beam_art(beam):
	var start = beam.owner.pos
	var x = beam.x
	var y = start.y+18
	var armed = beam.time<=0
	var tint = RED if not armed else Color("ff3b85")
	line(start.x,start.y,x,y,Color(tint,.65),2)
	var wide = 26 if armed else 2
	box(x-16,y,32,900-y,Color(tint,.42 if armed else .09))
	line(x,y,x,900,tint,wide)
	if armed:
		line(x,y,x,900,ICE,8)
	else:
		for n in 21:
			var a = y+42*n+fmod(clock*86,42)
			line(x-10,a-8,x,a,tint,2)
			line(x+10,a-8,x,a,tint,2)
	halo(Vector2(x,y),36,tint)
