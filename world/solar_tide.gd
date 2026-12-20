extends RefCounted

# Sundown's moving shelter visits the three main sectors. The pilot still
# fights the current formation. New locks wait until the shelter has passed.
const Patterns = preload("res://world/frontier_patterns.gd")
const DAMAGE = [13,18,21,23]
const BOOST = 4.0
const REST = 1.3
const NAMES = ["Solar tide","Switchback","Slalom"]
const ALERT = .43
const PING = .24
var walls = Patterns.new()
var scheduled = true
var active = false
var clean = true
var last_wave = 0
var sent = 0
var evaded = 0
var hits = 0
var warn = 0.0
var t = 0.0
var cooldown = 0.0

func reset():
	active = false
	clean = true
	last_wave = 0
	sent = 0
	evaded = 0
	hits = 0
	t = 0.0

func ready(g):
	if not g.standard_sector() or g.frontier.active>=0 or g.fleet.ending or g.wyrm.active:
		return false
	if g.wave==last_wave or not (g.wave in [1,4] or (g.wave==5 and (g.difficulty>=2 or g.command.rank))):
		return false
	# Between the escorts at beat 3 and the specialist's first volley.
	var start = g.Routes.INTERVALS[g.sector]*5-6.2
	return g.leg_time>=start and g.leg_time<start+5 and not g.cutters.active

func begin(g,intro,variant=-1):
	last_wave = g.wave
	sent += 1
	if variant<0:
		variant = 2 if g.wave==5 else 1 if g.wave==4 else 0
	# Very heavy ships need more time between reversals at keyboard speed.
	# They still cross the same distance and spend longer under enemy fire.
	var pace = minf(1.0,g.stats[6]/235.0)
	walls.prepare_shelter(g.pilot,g.difficulty,false,31.0 if intro else 0.0,variant,pace)
	warn = (2.35 if intro else 1.97)-.13*g.difficulty
	t = -warn
	clean = true
	cooldown = 0
	active = true
	g.sfx("tide",walls.focus.x)

func tick(g,dt):
	if not active:
		if scheduled and ready(g):
			begin(g,g.wave==1)
		return
	if last_wave!=g.wave or g.fleet.ending:
		active = false
		return
	var previous = t
	t = minf(t+dt,walls.duration())
	if previous<0 and t>=0:
		g.sfx("curtain",walls.focus.x)
	# Stereo, arrows and the danger zone follow the same route.
	var path = Patterns.PATHS[walls.route]
	for i in range(1,path.size()-1):
		var cue = walls.turn_time(i)-PING
		if previous<cue and t>=cue:
			var direction = walls.heading(i)
			g.sfx("rudder",720+direction*445,1.0 if direction>0 else .89)
	cooldown -= dt
	if walls.danger(3,t,g.pilot) and g.immune<=0 and cooldown<=0:
		clean = false
		hits += 1
		cooldown = REST
		g.damage(DAMAGE[g.difficulty],Vector2(signf(g.pilot.x-walls.center(t)),0))
	if t>=walls.duration():
		active = false
		g.cutters.wake = maxf(g.cutters.wake,1.6)
		if clean:
			evaded += 1
			g.overdrive = maxf(g.overdrive,BOOST)
			g.sfx("up",g.pilot.x)
			g.popup(g.pilot,"TIDE EVADED    /    OVERDRIVE",g.GREEN)

func pending_turn():
	var i = walls.segment(t)+1
	var path = Patterns.PATHS[walls.route]
	return i if i<path.size()-1 and walls.turn_time(i)-t<=ALERT else -1

func guidance():
	if t<0:
		return NAMES[walls.route].to_upper()+"    /    Follow the gap"
	var next = pending_turn()
	if next>=0:
		return ("Right" if walls.heading(next)>0 else "Left")+" in %.1f s"%maxf(.1,walls.turn_time(next)-t)
	if clean:
		return "Stay inside for Overdrive"
	return "Stay between the walls"

func hud(g):
	var y = 114 if g.pilot.y>245 else 817
	var next = pending_turn()
	var ink = g.ORANGE if next>=0 else Patterns.MINT
	var path = Patterns.PATHS[walls.route]
	var index = walls.segment(t)
	var remaining = -t if t<0 else walls.duration()-t
	var count = path.size()-1
	var width = 348+count*32
	var x = 720-width*.5
	g.frame(Rect2(x,y-24,width,40),Color("06101def"),Color(ink,.63))
	g.label(x+14,y+1,guidance(),16,ink,true)
	for i in count:
		var p = Vector2(x+296+i*32,y-5)
		var selected = i==index
		var color = g.ORANGE if i==next else Patterns.MINT if selected else g.SILVER if i>index else g.STEEL
		if selected:
			g.box(p.x-13,p.y-12,26,24,Patterns.MINT)
			color = g.INK
		elif i==next:
			g.draw_rect(Rect2(p-Vector2(13,12),Vector2(26,24)),color,false,2)
		var side = walls.heading(i)
		g.draw_polyline(PackedVector2Array([p+Vector2(-side*4,-7),p+Vector2(side*4,0),p+Vector2(-side*4,7)]),color,3,true)
	g.right(x+width-13,y+1,"%.1f s"%remaining,16,g.ICE,true)
	g.meter(x+1,y+13,width-2,remaining/(warn if t<0 else walls.duration()),ink,3)

func draw(g):
	if active:
		walls.shelter_walls(g,g.fleet.counter,t)
