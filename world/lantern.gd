extends RefCounted

# Side rescues live entirely in free flight. Each completed leg is saved with
# the pilot. Leaving the area puts the craft at the last safe checkpoint.
const Sector = preload("res://world/rogue_map.gd")
const Art = preload("res://ui/lantern_art.gd")
const CALLS = ["",
	"Lantern Six    /    You came back! Three pods west of the Rift.",
	"Foreman Ames    /    The Ministry welded us in. Cover our tug at midship.",
	"Medic Ora    /    East passage. I need an escort for the last patients."]
const RESCUED = ["",
	"Lantern Six    /    I saw your rescue lights. Voss had already opened fire.",
	"Foreman Ames    /    I sealed that recorder. They forged your call sign later.",
	"Medic Ora    /    They listed my patients as dead. We'll testify at High Court."]
const HOME = ["",
	"Lantern Six    /    Try our new thrusters. Your dash recharges 12% sooner.",
	"Foreman Ames    /    I tuned your coils. Your pulse recharges 15% sooner.",
	"Medic Ora    /    We'll patch you and your wingmate up between fights."]
const COURT = ["",
	"Lantern Six    /    I'm on the Court channel. Sending your rescue beacon log.",
	"Foreman Ames    /    I have the original seal. Voss can't deny it now.",
	"Medic Ora    /    My patients are on the line. Let the Court hear them."]
const PERKS = ["","Dash cooldown −12%","Pulse cooldown −15%","Field repairs for ship and wing"]
const PODS = [Vector2(-405,230),Vector2(-700,480),Vector2(-1020,285)]
const POD_RADIUS = 67.0
const TUG = Vector2.ZERO
const COVER = 166.0
const NORMALS = [Vector2.RIGHT,Vector2.DOWN,Vector2(0.70710678,-0.70710678)]
const BEAM = 34.0
const CUT_TIME = 2.1
const LANE = [Vector2(800,-220),Vector2(860,-36),Vector2(740,147),Vector2(800,330)]
const TETHER = 158.0
const LAUNCH_TIME = 1.15

var cutting = false
var cut_time = 0.0
var normal = Vector2.RIGHT
var beam_offset = 0.0
var retry = 0.0
var outside = 0.0
var linked = false
var transit = 0.0
var departures = []
var _helped = false
var _quiet = 0.0
var _home = 0
var _broadcast = Vector2i(-1,-1)

func _won(gear,area):
	var record = gear.arcade
	# Existing pilots can have wins from before distress calls were introduced.
	for site in record.gates.found(area):
		if record.gates.clear(gear,site):
			return true
		if site.route=="sector":
			for rank in range(1,record.gates.Commanders.LEVELS.size()):
				if record.gates.clear(gear,site,rank):
					return true
	return false

func _call(record,area):
	if not record.lantern.open(area):
		return ""
	Art.warm(area)
	return CALLS[area]

func arrive(a):
	cutting = false
	cut_time = 0
	retry = 0
	outside = 0
	linked = false
	departures.clear()
	_helped = false
	_quiet = 0
	var area = a.run.map.area
	var record = a.run.record
	var logbook = record.lantern
	transit = logbook.progress(Sector.MERCY)
	if area==Sector.PORT and logbook.count():
		Art.warm(area)
		var landing = _home
		_home = 0
		return HOME[landing] if logbook.saved(landing) else ""
	if area==Sector.COURT and logbook.count() and not record.evidence(2):
		var news = Vector2i(record.cycle,logbook.count())
		if news!=_broadcast:
			_broadcast = news
			if logbook.count()==3:
				return "Lantern Six    /    All three crews are live. Get us to the transmitter."
			for i in logbook.AREAS:
				if logbook.saved(i):
					return COURT[i]
	if area in logbook.AREAS:
		if logbook.active(area):
			Art.warm(area)
		elif not logbook.called(area) and _won(a.gear,area):
			return _call(record,area)
	return ""

func returned(a,site,victory):
	if victory and site and site.get("kind","")=="stargate" and site.area==a.run.map.area:
		return _call(a.run.record,site.area)
	return ""

func _closest_pod(run):
	var nearest = null
	for i in PODS.size():
		if run.record.lantern.marked(Sector.DRIFT,i):
			continue
		if nearest==null or run.pos.distance_squared_to(PODS[i])<run.pos.distance_squared_to(nearest):
			nearest = PODS[i]
	return nearest

func shuttle(distance):
	var leg = clampi(floori(distance),0,2)
	var t = clampf(distance-leg,0,1)
	var start = LANE[leg]
	var end = LANE[leg+1]
	return Vector2(lerpf(start.x,end.x,smoothstep(0,1,t)),lerpf(start.y,end.y,t))

func in_beam(pos):
	return absf((pos-TUG).dot(normal)-beam_offset)<=BEAM

func target(a):
	var run = a.run
	var area = run.map.area
	if not run.record or not run.record.lantern.active(area):
		return null
	match area:
		Sector.DRIFT: return _closest_pod(run)
		Sector.CINDER:
			if cutting:
				return TUG+normal*(96 if beam_offset<=0 else -96)
			return TUG
		Sector.MERCY: return shuttle(transit+(.57 if linked else 0.0))
	return null

func hint(a):
	var area = a.run.map.area
	if not a.run.record or not a.run.record.lantern.active(area):
		return ""
	var count = a.run.record.lantern.progress(area)
	match area:
		Sector.DRIFT: return "Fly through the pods west of the Rift    %d / 3"%count
		Sector.CINDER:
			if not cutting:
				return "Enter the tug's ring at midship    %d / 3 seals"%count
			if outside>0:
				return "Return to the ring    %d / 3 seals"%count
			return ("Dodge the beam inside the ring" if in_beam(a.run.pos) else "Stay in the ring, clear of the beam")+"    %d / 3 seals"%count
		Sector.MERCY:
			return ("Lead the shuttle south inside its ring" if linked else "Find the medical shuttle in the east passage")+"    %d / 3"%count
	return ""

func _wing_repair(run,amount):
	if run.record.enlisted() and run.wing_hp>0:
		run.wing_hp = minf(run.record.ROSTER[run.record.escort][3],run.wing_hp+amount)

func _medics(run,dt):
	# Repairs cannot reverse the death of a pilot or a hired gun.
	if run.recovery>0 or run.enemies.any(func(e): return e.engaged):
		_quiet = 0
		return
	_quiet += dt
	if _quiet>=3:
		_quiet = 1.5
		var hp = run.hull+run.wing_hp
		run.hull = minf(run.stats[5],run.hull+4)
		_wing_repair(run,4)
		if hp<run.hull+run.wing_hp:
			run.burst(run.pos,36,"63f5b8",.5,"",null,"guard")

func _checkpoint(a,index,pos):
	var run = a.run
	var area = run.map.area
	var logbook = run.record.lantern
	if not logbook.mark(area,index):
		return ""
	var safe = logbook.saved(area)
	if area==Sector.DRIFT or safe:
		departures.append({"area":area,"pos":pos,"age":0.0})
	# A rescue craft clears a small pocket of hostile fire as it lifts. The
	# benefit is once per checkpoint, even if the player doubles back later.
	run.rounds = run.rounds.filter(func(b): return not b.bad or b.pos.distance_to(run.pos)>210)
	run.hull = minf(run.stats[5],run.hull+12)
	run.shield = minf(run.stats[4],run.shield+18)
	_wing_repair(run,8)
	run.invincible = maxf(run.invincible,.65)
	run.wing_guard = maxf(run.wing_guard,.65)
	run.burst(run.pos,210,"6affc8",.45,"",null,"pulse")
	var message = PERKS[area] if safe else "Repairs    /    %d of 3"%logbook.progress(area)
	run.burst(run.pos,28,"78fbc6",1.8 if safe else 1.05,message,null,"loot")
	a.g.sfx("up" if safe else "recover")
	a.g.persist()
	if safe:
		_home = area
		return RESCUED[area]
	return ""

func _drift(a):
	var pod = _closest_pod(a.run)
	if pod!=null and a.run.pos.distance_to(pod)<=POD_RADIUS:
		return _checkpoint(a,PODS.find(pod),pod)
	return ""

func _cut(a,dt):
	var run = a.run
	retry = maxf(0,retry-dt)
	var distance = run.pos.distance_to(TUG)
	# A full dash can overshoot the ring. Freeze the lock briefly so a
	# pilot can turn back without having to restart the current seal.
	outside = outside+dt if distance>COVER else 0
	if cutting and outside>0 and outside<.55 and distance<COVER+110:
		return ""
	if retry>0 or outside>0:
		cutting = false
		cut_time = 0
		return ""
	var stage = run.record.lantern.progress(Sector.CINDER)
	if not cutting:
		# Each beam locks once. The safe space stays put for the whole cut.
		cutting = true
		normal = NORMALS[stage]
		beam_offset = clampf((run.pos-TUG).dot(normal),-COVER+BEAM,COVER-BEAM)
		a.g.sfx("lock")
	cut_time += dt
	if cut_time<CUT_TIME:
		return ""
	cutting = false
	cut_time = 0
	retry = .4
	if in_beam(run.pos):
		run.burst(run.pos,42,"ffb45e",.8,"Move off the beam",null,"guard")
		if not _helped:
			_helped = true
			return "Foreman Ames    /    Slip out of the orange beam. Stay in our ring."
		return ""
	return _checkpoint(a,stage,TUG)

func _escort(a,dt):
	var run = a.run
	var pos = shuttle(transit)
	var offset = run.pos-pos
	if offset.length()>TETHER or not run.map.clear_ray(pos,run.pos,12):
		if linked and not _helped:
			linked = false
			_helped = true
			return "Medic Ora    /    Lost your wake. I'll wait here until you're ready."
		linked = false
		return ""
	if not linked:
		linked = true
		a.g.sfx("equip")
	# Follow the pilot through the bulkhead. A shuttle can coast just ahead
	# of the ship but never crosses a checkpoint on its own while unattended.
	var stage = floori(transit)
	var speed = clampf((offset.y+54)*2.3,0,295)
	transit = minf(3,transit+speed*dt/(LANE[stage+1].y-LANE[stage].y))
	if floori(transit)>stage:
		return _checkpoint(a,stage,shuttle(transit))
	return ""

func advance(a,dt):
	var run = a.run
	var area = run.map.area
	if area==Sector.PORT or run.hull<=0:
		return ""
	for i in range(departures.size()-1,-1,-1):
		departures[i].age += dt
		if departures[i].age>=LAUNCH_TIME:
			departures.remove_at(i)
	var logbook = run.record.lantern
	if logbook.saved(Sector.MERCY):
		_medics(run,dt)
	if logbook.active(area):
		match area:
			Sector.DRIFT: return _drift(a)
			Sector.CINDER: return _cut(a,dt)
			Sector.MERCY: return _escort(a,dt)
	return ""

func paint(a):
	Art.paint(a,self)
