extends "res://flight.gd"

# A three-second, target-free slice of flight. The real arsenal calls the
# normal nozzle, missile, rank, mastery, living and core routines. No enemies,
# saves, random crits, XP, other player's input or second audio mixer.
const DURATION = 3.0
const FIRING = 2.45
const BUTTON = Rect2(352,145,190,44)
const PANEL_AREA = Rect2(352,200,590,417)
const FRAME = Rect2(425,63,590,417)
const SENSOR_Y = 116.0
const STEP = 1.0/60.0
var host
var selected_slot = 0
var parts = []
var delay = 0.0
var pulses = 0
var interval = 0.0
var marks = []

func _init():
	position = PANEL_AREA.position-FRAME.position
	pilot = Vector2(720,396)
	hide()

func roll_critical():
	return false

func sfx(key,x=NAN,ratio=1.0):
	host.sfx(key,x,ratio)

func start(yard):
	host = yard.game
	selected_slot = yard.mount
	options.values = host.options.values.duplicate(true)
	glow = host.glow
	gear.airframe = host.gear.airframe
	gear.core = host.gear.core
	parts = yard.candidate.duplicate(true)
	gear.equipped = parts.slice(0,8)
	gear.supports = parts.slice(8,11)
	refresh()
	shield = stats[4]
	hull = stats[5]
	arsenal.traces.clear()
	arsenal.volley = 0
	arsenal.salvos = 0
	flight_fx.reset()
	shots.clear()
	marks.clear()
	reload = 0
	missile_timer = 0
	delay = 0
	elapsed = 0
	pulses = 0
	show()
	fire_tick()
	queue_redraw()

func animate(dt):
	if not visible:
		return
	delay += minf(dt,.1)
	while delay>=STEP and visible:
		delay -= STEP
		fire_tick()
	queue_redraw()

func fire_tick():
	arsenal.tick(STEP)
	flight_fx.tick(self,STEP)
	elapsed += STEP
	clock = 0 if options.values.reduced_motion else elapsed
	reload -= STEP
	missile_timer -= STEP
	for b in shots.duplicate():
		var old = b.pos
		advance_round(b,STEP)
		if old.y>SENSOR_Y and b.pos.y<=SENSOR_Y:
			var fraction = inverse_lerp(old.y,b.pos.y,SENSOR_Y)
			stamp(lerpf(old.x,b.pos.x,fraction),ammo_color(b))
		if not FRAME.grow(-34).has_point(b.pos):
			shots.erase(b)
	if elapsed<FIRING:
		if selected_slot==0 and reload<=0:
			fire()
			for trace in arsenal.traces:
				stamp(trace.path[0].x,arsenal.RAIL)
			interval = reload
			pulses += 1
		elif selected_slot==1 and missile_timer<=0:
			arsenal.missiles(self,gear.equipped[1].model)
			interval = missile_timer
			pulses += 1
	if elapsed>=DURATION:
		hide()

func stamp(x,tint):
	if x>452 and x<988:
		marks.append([x,tint,elapsed])

func draw_marks():
	# Keep the spread readable between volleys, including instant rail shots.
	line(452,SENSOR_Y,988,SENSOR_Y,STEEL,1.5)
	for i in range(-13,14):
		var x = 720+i*20
		line(x,SENSOR_Y,x,SENSOR_Y-(9 if i%3==0 else 5),SILVER if i==0 else STEEL)
	for hit in marks:
		var age = elapsed-hit[2]
		if age>.85:
			continue
		var tint = Color(hit[1],1-smoothstep(.28,.85,age))
		var point = Vector2(hit[0],SENSOR_Y)
		draw_line(point+Vector2.UP*7,point+Vector2.DOWN*5,tint,3)
		if age<.21 and not (options.values.reduced_motion or options.values.low_flash):
			halo(point,21*(1-age/.21),tint)

func _draw():
	var tint = Color("ffad56") if selected_slot else flight_fx.GUN[gear.equipped[0].model]
	if Gear.Bio.alien(gear.equipped[selected_slot]):
		tint = Gear.Bio.BIO
	frame(FRAME,Color("071825"),STEEL)
	for x in range(440,1001,40):
		line(x,64,x,478,Color(tint,.08))
	for y in range(72,473,40):
		line(426,y,1013,y,Color(tint,.08))
	for r in [121,203,281]:
		draw_arc(pilot,r,PI,TAU,72,Color(tint,.22),1.4,true)
	for side in [-1,1]:
		for y in range(140,401,20):
			var l = 16 if y%100==0 else 7
			line(720+side*289,y,720+side*(289-l),y,STEEL,1.5)
	draw_marks()
	halo(pilot,161,Color(tint,.36))
	ship(pilot,flight_fx.SCALE,0,.53,gear.airframe,parts)
	flight_fx.draw(self)
	for b in shots:
		round_art(b,options.values.reduced_motion)
	arsenal.draw(self)
	caption(442,94,"TEST FIRE",17,tint)
	middle(720,94,gear.title(parts[selected_slot]),18,ICE,true)
	right(996,94,"%.1f s"%(DURATION-elapsed),17,ICE,true)
	label(443,435,"Volleys",15,SILVER)
	label(443,461,str(pulses),20,ICE,true)
	right(996,435,"Reload",15,SILVER)
	right(996,461,"%d ms"%roundi(interval*1000),20,ICE,true)
	meter(426,476,588,1-elapsed/DURATION,tint,3)
