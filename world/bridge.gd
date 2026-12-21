extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Tactics = preload("res://world/rogue_tactics.gd")
const Challenge = preload("res://world/difficulty.gd")
const Fields = preload("res://world/bridge_fields.gd")
const VENT = .94
const HUB = 56.0

# The bridge is one continuous fight. Half hull changes orders, never the
# health pool or the pilot's access to the rest of the ship.
const ORDERS = {
	Sector.CINDER:[["Flak ring","Press","Broadside","Guard fan","Press"],
		["Rush","Press","Flak ring","Barrage","Press"]],
	Sector.MERCY:[["Lances","Serum","Scalpel","Barrage","Guard fan"],
		["Quarantine","Serum","Scalpel","Broadside","Quarantine","Barrage"]],
	Sector.COURT:[["Echo","Sweep","Guard fan","Barrage"],
		["Sweep","Echo","Flak ring","Sweep","Barrage","Echo"]]
}
const TIMES = {"Press":.95,"Serum":1.45,"Scalpel":.88,"Quarantine":1.08,"Echo":1.05,"Sweep":1.15}
const POWER = {"Press":55,"Serum":0,"Scalpel":44,"Quarantine":38,"Echo":33,"Sweep":53}
const TIPS = {
	"Press":"Flank the bow and hit the vent",
	"Rush":"Dodge the ram or flank the bow",
	"Serum":"Catch the green capsule",
	"Scalpel":"Evade the three cuts",
	"Quarantine":"Keep clear of the pools",
	"Echo":"Lead the marks over Voss",
	"Sweep":"Fly inside the eye or flank"
}
var boss
var salvage
var screen = false
var active = false
var won = false
var stage = 1
var cue = 0
var order = ""
var tip = ""
var armor = false
var exposed = 0.0
var counters = 0
var impacts = 0
var last_impact = ""
var fields = []
var mine = preload("res://world/trail_mine.gd").new()
var remaining = 0
var next = 0.0
var lost = 0.0

func clear_order():
	fields.clear()
	remaining = 0
	order = ""
	tip = ""
	armor = false
	screen = false
	Tactics.clear(boss)
	boss.rush = 0

func cease(run):
	clear_order()
	run.beams = run.beams.filter(func(b):return not is_same(b.owner,boss))
	run.rounds = run.rounds.filter(func(b):return not b.get("flagship",false))

func withdraw(run):
	mine.reset()
	cease(run)
	active = false
	boss.engaged = false
	boss.cd = .53
	boss.stun = 0
	exposed = 0

func complete(run):
	withdraw(run)
	won = true

func counter(run,seconds):
	if exposed>0:
		return
	if boss.windup>0:
		boss.phase += 1
	if order=="Serum":
		# The intercepted capsule was the charge for the three cuts.
		boss.phase += 1
	clear_order()
	exposed = seconds
	boss.stun = seconds
	boss.cd = .42
	counters += 1
	run.burst(boss.pos,114,"8bffda",.45,"",null,"breach",boss.aim)

static func vulnerable(pilot_position,e):
	var delta = pilot_position-e.pos
	return delta.length_squared()>HUB*HUB and absf((-e.aim).angle_to(delta))<=VENT

func plating(run,amount):
	if screen:
		return amount*.5
	if vulnerable(run.pos,boss):
		counter(run,1.18)
		return amount
	return amount*.48

func advance_stage(run,g):
	cease(run)
	stage = 2
	run.phase_change(g,boss)

func select_order(run,dist):
	var sequence = ORDERS[run.map.area][stage-1]
	var action = sequence[boss.phase%sequence.size()]
	if action=="Rush" and dist>325:
		# A retreat can deny a ram, but cannot stall the whole rotation.
		return "Press" if boss.cd<-.39 else ""
	return action

func arm(run,g,action):
	var e = boss
	order = action
	tip = TIPS.get(action,"")
	cue += 1
	armor = run.map.area==Sector.CINDER and action in ["Press","Rush","Flak ring"]
	screen = action in ["Serum","Scalpel","Echo","Sweep"]
	if action=="Flak ring" and armor:
		tip = TIPS.Press
	if not TIMES.has(action):
		var power = (11+run.map.area*1.45)*Challenge.DAMAGE[run.level]*(1+.07*mini(10,run.record.cycle))
		Tactics.arm(e,power,action)
		if action=="Rush":
			e.power *= 1.56
			g.sfx("charge",720+e.pos.x-run.pos.x)
		return
	e.hint = action
	e.duration = TIMES[action]
	e.windup = e.duration
	e.power = POWER[action]*Challenge.DAMAGE[run.level]*(1+.045*mini(10,run.record.cycle))
	match action:
		"Press": Fields.press(run,self)
		"Serum": Fields.serum(run,self)
		"Scalpel": Fields.scalpel(run,self)
		"Echo","Quarantine":
			remaining = (3 if e.enraged else 2) if action=="Echo" else 1
			Fields.imprint(run,self)
		"Sweep":
			Fields.sweep(run,self)
			screen = run.pos.distance_to(e.pos)>=fields.front().hole

func release(run,g):
	var e = boss
	if not TIMES.has(order):
		armor = false
		run.attack(g,e)
		if e.phase==1 and not e.enraged:
			e.cd = .22 if run.map.area==Sector.CINDER else .43
		elif order=="Broadside":
			e.cd *= .73
		return
	e.phase += 1
	Tactics.clear(e)
	e.cd = (.52 if e.enraged else .67)*1.18/Challenge.RATE[run.level]
	if order=="Serum":
		e.cd = .14

func ram(run,g,dt):
	var before = boss.touch
	run.rush(g,boss,dt)
	if run.blink>0 and before<=0 and boss.touch>0 and boss.pos.distance_to(run.pos)<boss.radius+14:
		counter(run,1.18)

func evade(run,e,dt):
	var motion = e.pos.move_toward(e.home,dt*86)-e.pos
	e.pos = run.map.slide(e.pos,motion,e.radius)

func tick(run,g,dt):
	var e = boss
	e.flash -= dt
	e.touch -= dt
	e.alert -= dt
	e.age += dt
	e.motion = Vector2.ZERO
	var dist = e.pos.distance_to(run.pos)
	var visible = run.map.clear_ray(e.pos,run.pos)
	if not active:
		if not visible or dist>695:
			evade(run,e,dt)
			return
		active = true
		e.engaged = true
		e.cd = maxf(e.cd,.35)
		g.sfx("arrival")
	lost = 0.0 if visible else lost+dt
	if lost>1.0 or dist>765:
		withdraw(run)
		return
	if stage==1 and e.hp<=e.max*.5:
		advance_stage(run,g)
	if e.stun>0:
		exposed = maxf(0,e.stun-dt)
		e.stun = exposed
		return
	if e.rush>0:
		ram(run,g,dt)
		return
	if fields:
		if order=="Sweep":
			screen = run.pos.distance_to(e.pos)>=fields.front().hole
		Fields.tick(run,g,self,dt)
		if exposed>0:
			return
	if e.windup>0:
		e.windup -= dt
		if e.windup<=0:
			release(run,g)
		return
	if fields:
		return
	armor = false
	screen = false
	tip = ""
	if not visible:
		return
	var old = e.pos
	if e.pos.distance_to(e.home)>310:
		evade(run,e,dt)
	else:
		run.maneuver(e,dist,dt)
	e.motion = (e.pos-old)/dt
	if e.pos!=run.pos:
		e.aim = e.pos.direction_to(run.pos)
	e.tilt = Vector2.DOWN.angle_to(e.aim)/.31
	e.cd -= dt
	if e.cd<=0 and dist<632 and absf(run.pos.y-e.pos.y)<315:
		var action = select_order(run,dist)
		if action:
			arm(run,g,action)
