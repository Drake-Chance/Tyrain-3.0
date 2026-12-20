extends RefCounted

# Sundown's moving shelter visits the three main sectors. The pilot still
# fights the current formation. New locks wait until the shelter has passed.
const Patterns = preload("res://world/frontier_patterns.gd")
const DAMAGE = [13,18,21,23]
const BOOST = 4.0
const REST = 1.3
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

func begin(g,intro):
	last_wave = g.wave
	sent += 1
	walls.prepare_shelter(g.pilot,g.difficulty,false,31.0 if intro else 0.0)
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
	t = minf(t+dt,Patterns.LENGTH)
	if previous<0 and t>=0:
		g.sfx("curtain",walls.focus.x)
	# Point the next move out in stereo a fifth of a second before the turn.
	for fraction in [.25,.75]:
		var at_turn = Patterns.LENGTH*fraction
		if previous<at_turn-.2 and t>=at_turn-.2:
			var direction = -walls.turn if fraction<.5 else walls.turn
			g.sfx("rudder",720+direction*445,1.0 if direction>0 else .89)
	cooldown -= dt
	if walls.danger(3,t,g.pilot) and g.immune<=0 and cooldown<=0:
		clean = false
		hits += 1
		cooldown = REST
		g.damage(DAMAGE[g.difficulty],Vector2(signf(g.pilot.x-walls.center(t)),0))
	if t>=Patterns.LENGTH:
		active = false
		g.cutters.wake = maxf(g.cutters.wake,1.6)
		if clean:
			evaded += 1
			g.overdrive = maxf(g.overdrive,BOOST)
			g.sfx("up",g.pilot.x)
			g.popup(g.pilot,"TIDE EVADED    /    OVERDRIVE",g.GREEN)

func guidance():
	if t<0:
		return "SOLAR TIDE    /    Follow the green arrows     %.1f"%(-t)
	if clean:
		return "Stay in the gap for Overdrive     %.1f"%(Patterns.LENGTH-t)
	return "Stay between the walls     %.1f"%(Patterns.LENGTH-t)

func draw(g):
	if active:
		walls.shelter_walls(g,g.fleet.counter,t)
