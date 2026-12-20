extends RefCounted

# A sweep crosses the playfield once. Both the projected paths and collision
# use lanes(y), so pilots can read a changing gap well before it arrives.
const START = 92.0
const END = 885.0
const HOT = Color("ff4a26")
const COOL = Color("75fbd5")
var active = false
var serial = 0
var next = 11.5
var y = START
var warning = 0.0
var jam = 0.0
var lanes_x = []
var width = 120
var drift = 0.0
var spent = false
var hits = 0
var passes = 0

func lanes(height):
	var t = clampf((height-START)/(END-START),0,1)
	var shift = drift*sin(t*PI*.8)
	var gaps = []
	for x in lanes_x:
		gaps.append(x+shift)
	return gaps

func closest(p):
	var x = -2000
	for lane in lanes(p.y):
		if absf(p.x-lane)<absf(p.x-x):
			x = lane
	return x

func arm(game):
	var id = game.siege.active
	serial += 1
	active = true
	spent = false
	y = START
	warning = [1.9,1.55,1.32,1.14][game.difficulty]
	width = [160,135,118,103][game.difficulty]
	var dir = 1 if serial%2 else -1
	# Two fixed channels, a crossing channel, or two drifting channels.
	match id:
		0:
			lanes_x = [366+104*dir,1074+104*dir]
			drift = 0
		1:
			lanes_x = [720-316*dir]
			drift = 518*dir
			width += 24
		2:
			lanes_x = [389-128*dir,1051-128*dir]
			drift = 284*dir
	next = game.elapsed+11.5-game.difficulty-.52*game.siege.phase
	game.sfx("alarm")

func tick(game,dt):
	jam = maxf(0,jam-dt)
	if not active:
		if game.elapsed>=next and game.siege.countdown<=0:
			arm(game)
		return
	if warning>0:
		warning -= dt
		if warning<=0:
			game.sfx("rail")
		return
	y += dt*[335,412,472,538][game.difficulty]
	var p = game.pilot
	# Crossing once is final, including invulnerable dashes and pulse.
	if not spent and y>=p.y-14:
		spent = true
		if absf(closest(p)-p.x)<=width-10:
			game.score += 450
			passes += 1
			game.popup(p,"SLIPSTREAM   +450",COOL)
		elif game.immune<=0:
			hits += 1
			jam = 5.0
			game.damage(56)
			game.popup(p,"SHIELD JAM",game.ORANGE)
	if y>END:
		active = false

func segment(game,x1,x2):
	if x2<=x1:
		return
	var live = warning<=0
	game.line(x1,y,x2,y,Color("230913bb"),21)
	game.line(x1,y,x2,y,Color(HOT,.42 if live else .23),18)
	game.line(x1,y,x2,y,HOT,9 if live else 3)
	if live:
		game.line(x1,y,x2,y,Color("fff1a2"),3)
	for x in [x1,x2]:
		game.halo(Vector2(x,y),28,Color(HOT,.78))
		game.draw_circle(Vector2(x,y),6,game.ICE if live else HOT)

func draw(game):
	if not active:
		return
	var gaps = lanes(y)
	var start = 0.0
	for i in gaps.size():
		var x = gaps[i]
		segment(game,start,x-width)
		start = x+width
		var last = Vector2(x,y)
		for j in range(1,23):
			var h = lerpf(y,END,j/22.0)
			var p = Vector2(lanes(h)[i],h)
			for side in [-1,1]:
				var d = Vector2(side*width,0)
				game.draw_line(last+d,p+d,Color(game.INK,.6),5,true)
				game.draw_line(last+d,p+d,Color(COOL,.83),2,true)
			last = p
		var anchor = Vector2(lanes(game.pilot.y)[i],game.pilot.y)
		if y<anchor.y+20:
			for side in [-1,1]:
				var edge = anchor+Vector2(side*width,0)
				for k in [-1,1]:
					var cut = edge+Vector2(-side*18,0)
					game.draw_line(edge+Vector2(0,k*14),cut,game.INK,8,true)
					game.draw_line(edge+Vector2(0,k*14),cut,COOL,4,true)
		if warning>0:
			game.box(x-86,y-10,172,31,game.INK)
			game.middle(x,y+12,"GAP    •    %.1f s"%warning,18,COOL,true)
	segment(game,start,1440)
