extends RefCounted

# When the last pump goes quiet, a trail of feeding lights returns to the
# shallows. Each one is a permanent checkpoint for this warrant.
const Tide = preload("res://world/tide.gd")
const Salvage = preload("res://world/salvage.gd")
const Art = preload("res://ui/brine_art.gd")
const LIGHTS = [Vector2(-575,1230),Vector2(-1045,990),Tide.NEST]
const KEYS = ["6/light/1","6/light/2","6/nest"]
const RADIUS = 85.0
var part
var ripple = 0.0
var last = Vector2.ZERO
var carried = 0

func arrive():
	part = null
	ripple = 0.0
	carried = 0

static func count(state):
	if state.taken.has(KEYS[2]):
		return 3
	return 0 if not state.taken.has(KEYS[0]) else 2 if state.taken.has(KEYS[1]) else 1

static func target(a):
	if a.run.map.area!=Tide.ZONE or Tide.count(a.run.record)<3:
		return null
	var i = count(a.run.record)
	return LIGHTS[i] if i<LIGHTS.size() else null

func advance(a,dt):
	ripple = maxf(0,ripple-dt)
	var run = a.run
	var p = target(a)
	if p==null or run.hull<=0 or run.pos.distance_squared_to(p)>RADIUS*RADIUS:
		return
	var i = count(run.record)
	run.record.taken[KEYS[i]] = true
	last = p
	ripple = .87
	carried = i+1
	a.ambience.bloom(i)
	if i==0:
		run.shield = run.stats[4]
		run.burst(p,30,"94ffbd",1.15,"Shield restored")
	elif i==1:
		run.charge = 0
		run.dash = 0
		run.burst(p,30,"94ffbd",1.15,"Systems ready")
	else:
		part = run.gear.graft(6)
		part.level = 6
		run.loot(a.g,part,p,Salvage.WITNESS)
	a.g.persist()

func paint(a,d):
	Art.paint(a,self,d)
